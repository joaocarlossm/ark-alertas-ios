import ARKCore
import Foundation
import Observation
import WidgetKit

/// Título/corpo do push que abriu (ou chegou para) uma entrada; serve de cabeçalho quando ela não está no cache.
struct ResumoPush: Equatable, Sendable {
    var titulo: String
    var corpo: String
}

@MainActor
@Observable
final class Ambiente {
    static let compartilhado = Ambiente()

    var token: String?
    var rota: RotaNotificacao = .nenhuma
    var saude: Saude?
    var config: ConfigARK?
    var precisaToken = false
    var erro: String?
    var api: APIARK?
    var repositorio: Repositorio?
    var entradasHoje: [Entrada] = []
    /// Entrada cuja folha de marcação está aberta.
    var entradaAberta: String?
    var aviso: String?
    /// Tela "Reconectar ARKbancada" aberta (rota do push `ark_sessao` ou botão em Ajustes).
    var reconectarAberto = false
    /// Aba pedida por uma rota de notificação.
    var abaPedida: AbaApp?
    /// Último resumo de push por id de entrada.
    var resumosPush: [String: ResumoPush] = [:]

    @ObservationIgnored private var pendentes: [String: String] = [:]

    init() {
        if let salvo = Chaveiro.ler() { configurar(token: salvo) }
    }

    private func configurar(token: String) {
        let cliente = ClienteAPI(base: Constantes.base, token: token)
        self.token = token
        api = cliente
        let pasta = URL.applicationSupportDirectory.appendingPathComponent("ARK", isDirectory: true)
        try? FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        repositorio = Repositorio(api: cliente, armazenamento: ArquivoArmazenamento(diretorio: pasta))
    }

    /// Valida o token com `saude()`; só grava no Keychain se o servidor aceitar.
    func salvarToken(_ bruto: String) async -> Bool {
        let novo = bruto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !novo.isEmpty else {
            erro = "Cole o token"
            return false
        }
        let cliente = ClienteAPI(base: Constantes.base, token: novo)
        do {
            let s = try await cliente.saude()
            try Chaveiro.gravar(novo)
            configurar(token: novo)
            saude = s
            precisaToken = false
            erro = nil
            await enviarPendentes()
            return true
        } catch ErroAPI.naoAutorizado {
            erro = "Token recusado pelo servidor"
        } catch is Chaveiro.Falha {
            erro = "Não foi possível guardar o token no Keychain"
        } catch {
            erro = "Sem conexão com o servidor"
        }
        return false
    }

    /// Guarda o token de push e envia assim que houver API (o push pode chegar antes do token da API).
    func registrarToken(_ hex: String, tipo: String) {
        pendentes[tipo] = hex
        Task { await enviarPendentes() }
    }

    private func enviarPendentes() async {
        guard let api, !precisaToken else { return }
        for (tipo, hex) in pendentes {
            do {
                try await api.registrarDispositivo(token: hex, tipo: tipo)
                if pendentes[tipo] == hex { pendentes[tipo] = nil }
            } catch {
                if tratar(error) { return }
            }
        }
    }

    @ObservationIgnored private var emAndamento: Task<Void, Never>?
    @ObservationIgnored private var diasEmAndamento = 0
    @ObservationIgnored private var tarefaAviso: Task<Void, Never>?

    /// Mostra um aviso e o apaga sozinho depois de ~4 s.
    func mostrarAviso(_ texto: String) {
        aviso = texto
        tarefaAviso?.cancel()
        tarefaAviso = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if !Task.isCancelled { aviso = nil }
        }
    }

    /// `dias`: janela de consulta (hoje − dias até hoje). Se já há uma atualização em curso, espera por ela;
    /// se o pedido é de uma janela maior que a em curso, roda outra depois com a janela maior.
    func atualizarTudo(dias: Int = 1) async {
        if let t = emAndamento {
            let feitos = diasEmAndamento
            await t.value
            if dias > feitos { await atualizarTudo(dias: dias) }
            return
        }
        diasEmAndamento = dias
        let t = Task { @MainActor in
            await self.executarAtualizacao(dias: dias)
            self.emAndamento = nil
        }
        emAndamento = t
        await t.value
    }

    /// Reenvia a fila; avisa o widget se algo foi enviado.
    @discardableResult
    func enviarFila() async -> Int {
        guard let repositorio else { return 0 }
        let n = await repositorio.enviarFila()
        if n > 0 { WidgetCenter.shared.reloadAllTimelines() }
        return n
    }

    func guardarResumo(id: String, titulo: String, corpo: String) {
        guard !id.isEmpty, !(titulo.isEmpty && corpo.isEmpty) else { return }
        resumosPush[id] = ResumoPush(titulo: titulo, corpo: corpo)
    }

    private func executarAtualizacao(dias: Int) async {
        guard let api, let repositorio, !precisaToken else { return }

        await enviarPendentes()
        await enviarFila()
        await recarregarEntradas()

        let hoje = Datas.diaBrasilia(Date())
        var falhou = false
        do { try await repositorio.atualizar(desde: Datas.somarDias(hoje, -dias), ate: hoje) }
        catch { if tratar(error) { return }; falhou = true }
        do { saude = try await api.saude() }
        catch { if tratar(error) { return }; falhou = true }
        do { config = try await api.config() }
        catch { if tratar(error) { return }; falhou = true }
        if !falhou { erro = nil }
        await recarregarEntradas()
        WidgetCenter.shared.reloadAllTimelines()
        await encerrarAtividadesMarcadas()
    }

    /// Encerra Live Activities de entradas que já estão marcadas no cache.
    func encerrarAtividadesMarcadas() async {
        guard let repositorio else { return }
        let marcadas = Set(await repositorio.entradas().filter { !$0.pendenteMarcacao }.map(\.id))
        await AtividadesAoVivo.encerrar(entradaIds: marcadas)
    }

    func recarregarEntradas() async {
        guard let repositorio else { return }
        entradasHoje = await repositorio.entradas(doDia: Datas.diaBrasilia(Date()))
    }

    /// Marca e atualiza a lista; encerra a Live Activity se o servidor aceitou.
    /// `primeiroNaFila`: grava na fila antes da rede (ações em segundo plano).
    func marcar(id: String, situacao: Situacao, odd: Double?, stake: Double?,
                primeiroNaFila: Bool = false) async -> ResultadoMarcacao {
        guard let repositorio else { return .recusada("Sem conexão com o servidor") }
        let r = primeiroNaFila
            ? await repositorio.marcarPrimeiroNaFila(id: id, situacao: situacao, odd: odd, stake: stake)
            : await repositorio.marcar(id: id, situacao: situacao, odd: odd, stake: stake)
        switch r {
        case .enviada, .naFila: await AtividadesAoVivo.encerrar(entradaId: id)
        case .recusada: break
        }
        await recarregarEntradas()
        WidgetCenter.shared.reloadAllTimelines()
        return r
    }

    func abrir(rota: RotaNotificacao) {
        switch rota {
        case .entrada(let id):
            reconectarAberto = false
            entradaAberta = id
        case .reconectarARK:
            abaPedida = .ajustes
            reconectarAberto = true
        case .saude: abaPedida = .ajustes
        case .nenhuma: break
        }
    }

    /// Apaga o token do Keychain e volta para a TelaToken.
    func trocarToken() {
        Chaveiro.apagar()
        token = nil
        api = nil
        repositorio = nil
        saude = nil
        config = nil
        entradasHoje = []
        entradaAberta = nil
        reconectarAberto = false
        precisaToken = false
        erro = nil
    }

    /// `arkalertas://entrada/<id>`
    func abrir(url: URL) {
        guard url.scheme == "arkalertas", url.host == "entrada" else { return }
        let id = url.lastPathComponent
        if !id.isEmpty, id != "/" {
            reconectarAberto = false
            entradaAberta = id
        }
    }

    /// Só o 401 mexe no estado global; outros erros ficam com a mensagem da própria tela.
    @discardableResult
    func tratarNaoAutorizado(_ e: Error) -> Bool {
        guard let e = e as? ErroAPI, e == .naoAutorizado else { return false }
        return tratar(e)
    }

    /// Devolve true se o erro foi "não autorizado" (token inválido: para tudo).
    @discardableResult
    func tratar(_ e: Error) -> Bool {
        if let e = e as? ErroAPI, e == .naoAutorizado {
            precisaToken = true
            erro = "Token recusado pelo servidor"
            return true
        }
        erro = "Sem conexão com o servidor"
        return false
    }
}
