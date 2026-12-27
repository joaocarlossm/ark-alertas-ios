import ARKCore
import SwiftUI

struct Ajustes: View {
    @Environment(Ambiente.self) private var ambiente
    @State private var oddTextos: [String: String] = [:]
    /// Texto preenchido a partir do servidor; só o que difere disso foi editado pelo usuário.
    @State private var oddOriginais: [String: String] = [:]
    @State private var stakeOriginal = ""
    @State private var stakeTexto = ""
    @State private var carregado = false
    @State private var salvando = false
    @State private var mensagem: String?
    @State private var mensagemErro = false
    @State private var fila = 0
    @State private var recusadas = 0
    @State private var enviandoFila = false
    @State private var testando = false
    @State private var confirmarTroca = false

    private var codigos: [String] {
        let extras = (ambiente.config?.oddMin.keys.filter { !InfoAlerta.ordem.contains($0) } ?? []).sorted()
        return InfoAlerta.ordem + extras
    }

    var body: some View {
        @Bindable var amb = ambiente
        ScrollView {
            VStack(spacing: 16) {
                Text("Ajustes")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(Tema.texto)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let aviso = ambiente.aviso {
                    Text(aviso)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tema.pendente)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .onTapGesture { ambiente.aviso = nil }
                }
                configuracao
                servidor
                filaCard
                acoes
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .task { await iniciar() }
        .refreshable { await ambiente.atualizarTudo(); preencher(forcar: false); await contarFila() }
        .sheet(isPresented: $amb.reconectarAberto) {
            ReconectarARK()
                .presentationCornerRadius(Tema.cantoSheet)
                .presentationBackground(Tema.fundo)
        }
        .confirmationDialog("Trocar o token?", isPresented: $confirmarTroca, titleVisibility: .visible) {
            Button("Trocar token", role: .destructive) { ambiente.trocarToken() }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("O token atual será apagado deste aparelho.")
        }
    }

    // MARK: seções

    private var configuracao: some View {
        card {
            titulo("Odd mínima por alerta")
            ForEach(codigos, id: \.self) { c in
                HStack {
                    SeloAlerta(codigo: c)
                    Spacer()
                    campo(Binding(get: { oddTextos[c] ?? "" }, set: { oddTextos[c] = $0 }), "1,40")
                }
            }
            Divider().overlay(Tema.borda)
            HStack {
                Text("Stake padrão (R$)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tema.texto)
                Spacer()
                campo($stakeTexto, "10,00")
            }
            if let mensagem {
                Text(mensagem)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(mensagemErro ? Tema.red : Tema.green)
            }
            botao(salvando ? "Salvando…" : "Salvar", destaque: true, desligado: salvando || !carregado) {
                Task { await salvar() }
            }
        }
    }

    private var servidor: some View {
        card {
            titulo("Servidor")
            if let s = ambiente.saude {
                linha("Último alerta", s.ultimoAlertaEm.map(Self.hora) ?? "—")
                linha("Última batida do leitor", s.listenerBatida.map(Self.hora) ?? "—")
                linha("Leitor", s.listenerVivo ? "vivo" : "parado", cor: s.listenerVivo ? Tema.green : Tema.red)
                linha("Sessão ARKbancada", s.arkSessaoValida ? "válida" : "expirada",
                      cor: s.arkSessaoValida ? Tema.green : Tema.red)
            } else {
                Text("Sem dados do servidor ainda.")
                    .font(.system(size: 14)).foregroundStyle(Tema.secundario)
            }
            botao("Reconectar ARKbancada", destaque: ambiente.saude?.arkSessaoValida == false) {
                ambiente.reconectarAberto = true
            }
            botao(testando ? "Enviando…" : "Enviar notificação de teste", desligado: testando) {
                Task { await testar() }
            }
        }
    }

    private var filaCard: some View {
        card {
            HStack {
                Text("Marcações na fila: \(fila)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tema.texto)
                Spacer()
            }
            botao(enviandoFila ? "Enviando…" : "Enviar agora", desligado: enviandoFila || fila == 0) {
                Task { await enviarFila() }
            }
            Divider().overlay(Tema.borda)
            HStack {
                Text("Recusadas pelo servidor: \(recusadas)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(recusadas > 0 ? Tema.pendente : Tema.texto)
                Spacer()
            }
            if recusadas > 0 {
                Text("O servidor não aceitou estas marcações ao reenviar (valor inválido ou entrada inexistente). Confira as entradas e marque de novo se preciso.")
                    .font(.system(size: 12)).foregroundStyle(Tema.secundario)
                botao("Limpar recusadas") { Task { await limparRecusadas() } }
            }
        }
    }

    private var acoes: some View {
        card {
            botao("Trocar token") { confirmarTroca = true }
            Text(Constantes.base.absoluteString)
                .font(.system(size: 11)).foregroundStyle(Tema.secundario)
        }
    }

    // MARK: componentes

    private func card<C: View>(@ViewBuilder _ conteudo: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12, content: conteudo)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Tema.cantoCard, style: .continuous).fill(Tema.card))
            .overlay(RoundedRectangle(cornerRadius: Tema.cantoCard, style: .continuous).stroke(Tema.borda))
    }

    private func titulo(_ t: String) -> some View {
        Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(Tema.secundario)
    }

    private func linha(_ nome: String, _ valor: String, cor: Color = Tema.texto) -> some View {
        HStack {
            Text(nome).font(.system(size: 14)).foregroundStyle(Tema.secundario)
            Spacer()
            Text(valor).font(.system(size: 14, weight: .semibold)).foregroundStyle(cor)
        }
    }

    private func campo(_ texto: Binding<String>, _ dica: String) -> some View {
        TextField(dica, text: texto)
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.trailing)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(Tema.texto)
            .frame(width: 96)
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Tema.cardAlto))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Tema.borda))
    }

    private func botao(_ texto: String, destaque: Bool = false, desligado: Bool = false,
                       acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            Text(texto)
                .font(.system(size: 15, weight: .bold))
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .foregroundStyle(destaque ? Tema.sobreVerde : Tema.texto)
                .background(Capsule().fill(destaque ? Tema.green : Tema.cardAlto))
                .overlay(Capsule().stroke(destaque ? Color.clear : Tema.borda))
        }
        .buttonStyle(.plain)
        .disabled(desligado)
        .opacity(desligado ? 0.5 : 1)
    }

    // MARK: lógica

    private static func hora(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.timeZone = Datas.fusoBrasilia
        f.dateFormat = "dd/MM HH:mm"
        return f.string(from: d) + " (Brasília)"
    }

    private func iniciar() async {
        await contarFila()
        if ambiente.config == nil { await ambiente.atualizarTudo() }
        preencher(forcar: false)
    }

    private func contarFila() async {
        fila = await ambiente.repositorio?.pendentesNaFila() ?? 0
        recusadas = await ambiente.repositorio?.contarRecusadas() ?? 0
    }

    private func limparRecusadas() async {
        await ambiente.repositorio?.limparRecusadas()
        await contarFila()
    }

    /// Preenche os campos com a config do servidor; não sobrescreve o que o usuário está digitando.
    private func preencher(forcar: Bool) {
        guard let cfg = ambiente.config else { return }
        if carregado && !forcar { return }
        for c in codigos { oddTextos[c] = cfg.oddMin[c].map(Formato.odd) ?? "" }
        oddOriginais = oddTextos
        stakeTexto = Formato.odd(cfg.stakePadrao)
        stakeOriginal = stakeTexto
        carregado = true
    }

    private static func lerStake(_ t: String) -> Double? {
        let s = t.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard !s.isEmpty, s.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }),
              let v = Double(s), v.isFinite, v > 0, v <= 100_000 else { return nil }
        return v
    }

    private func salvar() async {
        guard let api = ambiente.api, let atual = ambiente.config else { return }
        var mudou: [String: Double] = [:]
        for c in codigos {
            let texto = oddTextos[c] ?? ""
            // Campo não editado nunca vai ao servidor (o texto é arredondado em 2 casas).
            if texto == (oddOriginais[c] ?? "") { continue }
            guard let v = Formato.lerOdd(texto) else {
                return erro("Odd inválida em \(InfoAlerta.nome(c))")
            }
            if abs(v - (atual.oddMin[c] ?? 0)) > 0.0001 { mudou[c] = v }
        }
        var novoStake: Double?
        if stakeTexto != stakeOriginal {
            guard let stake = Self.lerStake(stakeTexto) else { return erro("Stake inválido") }
            if abs(stake - atual.stakePadrao) > 0.0001 { novoStake = stake }
        }
        if mudou.isEmpty && novoStake == nil {
            mensagemErro = false; mensagem = "Nada mudou"; return
        }
        salvando = true
        mensagem = nil
        defer { salvando = false }
        do {
            let nova = try await api.salvarConfig(oddMin: mudou.isEmpty ? nil : mudou, stakePadrao: novoStake)
            ambiente.config = nova
            preencher(forcar: true)
            mensagemErro = false
            mensagem = "Salvo"
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled { return }
            if ambiente.tratarNaoAutorizado(error) { return }
            if case ErroAPI.invalido = error { erro("Valor recusado pelo servidor") }
            else { erro("Não foi possível salvar") }
        }
    }

    private func erro(_ texto: String) {
        mensagemErro = true
        mensagem = texto
    }

    private func testar() async {
        guard let api = ambiente.api else { return }
        testando = true
        defer { testando = false }
        do {
            let enviado = try await api.testePush()
            ambiente.mostrarAviso(enviado ? "Notificação de teste enviada" : "Push não configurado no servidor")
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled { return }
            if ambiente.tratarNaoAutorizado(error) { return }
            ambiente.mostrarAviso("Não foi possível enviar o teste")
        }
    }

    private func enviarFila() async {
        guard ambiente.repositorio != nil else { return }
        enviandoFila = true
        defer { enviandoFila = false }
        let enviadas = await ambiente.enviarFila()
        await contarFila()
        await ambiente.recarregarEntradas()
        ambiente.mostrarAviso(enviadas > 0 ? "Marcações enviadas: \(enviadas)" : "Nada foi enviado; confira a conexão")
    }
}
