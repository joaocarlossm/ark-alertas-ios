import ARKCore
import Foundation
import Observation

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

    @ObservationIgnored private var pendentes: [String: String] = [:]
    @ObservationIgnored private var atualizando = false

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

    func atualizarTudo() async {
        guard let api, let repositorio, !precisaToken, !atualizando else { return }
        atualizando = true
        defer { atualizando = false }

        await enviarPendentes()
        _ = await repositorio.enviarFila()
        await recarregarEntradas()

        let hoje = Datas.diaBrasilia(Date())
        var falhou = false
        do { try await repositorio.atualizar(desde: Datas.somarDias(hoje, -30), ate: hoje) }
        catch { if tratar(error) { return }; falhou = true }
        do { saude = try await api.saude() }
        catch { if tratar(error) { return }; falhou = true }
        do { config = try await api.config() }
        catch { if tratar(error) { return }; falhou = true }
        if !falhou { erro = nil }
        await recarregarEntradas()
    }

    func recarregarEntradas() async {
        guard let repositorio else { return }
        entradasHoje = await repositorio.entradas(doDia: Datas.diaBrasilia(Date()))
    }

    /// Marca e atualiza a lista; encerra a Live Activity se o servidor aceitou.
    func marcar(id: String, situacao: Situacao, odd: Double?, stake: Double?) async -> ResultadoMarcacao {
        guard let repositorio else { return .recusada("Sem conexão com o servidor") }
        let r = await repositorio.marcar(id: id, situacao: situacao, odd: odd, stake: stake)
        switch r {
        case .enviada, .naFila: await AtividadesAoVivo.encerrar(entradaId: id)
        case .recusada: break
        }
        await recarregarEntradas()
        return r
    }

    func abrir(rota: RotaNotificacao) {
        if case .entrada(let id) = rota { entradaAberta = id }
    }

    /// `arkalertas://entrada/<id>`
    func abrir(url: URL) {
        guard url.scheme == "arkalertas", url.host == "entrada" else { return }
        let id = url.lastPathComponent
        if !id.isEmpty, id != "/" { entradaAberta = id }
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
