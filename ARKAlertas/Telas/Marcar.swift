import ARKCore
import SwiftUI

struct IdEntrada: Identifiable { let id: String }

struct Marcar: View {
    @Environment(Ambiente.self) private var ambiente
    @Environment(\.dismiss) private var fechar
    let entradaId: String

    @State private var entrada: Entrada?
    @State private var situacao: Situacao = .peguei
    @State private var oddTexto = ""
    @State private var stakeTexto = ""
    @State private var carregou = false
    @State private var salvando = false
    @State private var erro: String?
    @State private var naFila = false

    private var oddMin: Double? { entrada.flatMap { ambiente.config?.oddMin[$0.alerta] } }
    private var oddLida: Double? { Formato.lerOdd(oddTexto) }
    private var stakeLida: Double? { lerStake(stakeTexto) }
    private var abaixoDoMinimo: Bool {
        guard situacao == .peguei, let o = oddLida, let m = oddMin else { return false }
        return o < m
    }

    var body: some View {
        ZStack {
            Tema.fundo.ignoresSafeArea()
            if let entrada {
                ScrollView { conteudo(entrada).padding(20) }
                    .scrollDismissesKeyboard(.interactively)
            } else if carregou {
                // Sem a entrada no cache (ex.: offline): marca só pelo id; a fila guarda até haver rede.
                ScrollView { conteudo(nil).padding(20) }
                    .scrollDismissesKeyboard(.interactively)
            } else {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("Carregando…").font(.system(size: 13)).foregroundStyle(Tema.secundario)
                }
            }
        }
        .onChange(of: ambiente.config) { _, nova in
            if stakeTexto.isEmpty, let s = nova?.stakePadrao { stakeTexto = Formato.odd(s) }
        }
        .onChange(of: ambiente.entradasHoje) { _, _ in
            if entrada == nil { Task { _ = await procurar() } }
        }
        .onChange(of: situacao) { _, _ in naFila = false }
        .onChange(of: oddTexto) { _, _ in naFila = false }
        .onChange(of: stakeTexto) { _, _ in naFila = false }
        .task {
            if await procurar() { carregou = true; return }
            await ambiente.atualizarTudo()
            _ = await procurar()
            if stakeTexto.isEmpty, let s = ambiente.config?.stakePadrao { stakeTexto = Formato.odd(s) }
            carregou = true
        }
    }

    /// Procura a entrada no cache local; ao achar, preenche os campos (uma vez).
    private func procurar() async -> Bool {
        guard entrada == nil else { return true }
        let todas = await ambiente.repositorio?.entradas() ?? []
        guard let achada = todas.first(where: { $0.id == entradaId }) else { return false }
        entrada = achada
        if let s = achada.situacao { situacao = s }
        if let o = achada.odd { oddTexto = Formato.odd(o) }
        if let stake = achada.stake ?? ambiente.config?.stakePadrao { stakeTexto = Formato.odd(stake) }
        naFila = false
        return true
    }

    private func conteudo(_ e: Entrada?) -> some View {
        VStack(spacing: 18) {
            HStack {
                Text("Marcar entrada")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(Tema.texto)
                Spacer()
                Button { fechar() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Tema.texto)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Tema.cardAlto))
                }
                .accessibilityLabel("Fechar")
            }
            if let e { resumo(e) } else { resumoMinimo }
            seletor
            if situacao == .peguei { campos }
            if let erro {
                Text(erro).font(.system(size: 13, weight: .semibold)).foregroundStyle(Tema.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if naFila {
                Text("Sem conexão — será enviado depois")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Tema.pendente)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button(action: salvar) {
                Text(naFila ? "Fechar" : "Salvar")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Tema.sobreVerde)
                    .frame(maxWidth: .infinity).frame(height: 56)
                    .background(Capsule().fill(Tema.green))
                    .opacity(salvando ? 0.5 : 1)
            }
            .disabled(salvando)
        }
    }

    /// Cabeçalho sem a entrada: título/corpo do push, se houver; senão só o id.
    private var resumoMinimo: some View {
        let push = ambiente.resumosPush[entradaId]
        return VStack(alignment: .leading, spacing: 2) {
            Text(push.map { $0.titulo.isEmpty ? "Entrada \(entradaId)" : $0.titulo } ?? "Entrada \(entradaId)")
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(Tema.texto)
                .lineLimit(2)
            if let corpo = push?.corpo, !corpo.isEmpty {
                Text(corpo).font(.system(size: 12)).foregroundStyle(Tema.secundario).lineLimit(3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Tema.cardAlto))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Tema.borda, lineWidth: 1))
    }

    private func resumo(_ e: Entrada) -> some View {
        let cor = Tema.corAlerta(e.alerta)
        return HStack(spacing: 12) {
            HStack(spacing: -10) {
                Escudo(url: e.escudoCasa, nome: e.casa, cor: cor, tamanho: 38)
                Escudo(url: e.escudoFora, nome: e.fora, cor: cor, tamanho: 38)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("\(e.casa ?? "?") x \(e.fora ?? "?")")
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(Tema.texto)
                    .lineLimit(1)
                Text("\(InfoAlerta.nome(e.alerta)) · \(Formato.minuto(e.minuto)) · \(Formato.placar(e.placarAviso))")
                    .font(.system(size: 12)).foregroundStyle(Tema.secundario)
            }
            Spacer(minLength: 0)
            if let m = oddMin { ChipPilula(texto: "mín. " + Formato.odd(m), cor: cor) }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Tema.cardAlto))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Tema.borda, lineWidth: 1))
    }

    private var seletor: some View {
        HStack(spacing: 8) {
            ForEach(Situacao.allCases, id: \.self) { s in
                let ativa = s == situacao
                Button { situacao = s; erro = nil } label: {
                    Text(rotulo(s))
                        .font(.system(size: 13, weight: .bold))
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(ativa ? Tema.sobreVerde : Tema.texto)
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .background(Capsule().fill(ativa ? Tema.green : Tema.cardAlto))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func rotulo(_ s: Situacao) -> String {
        switch s {
        case .peguei: return "Peguei"
        case .naoPeguei: return "Não peguei"
        case .semTempo: return "Não deu tempo"
        }
    }

    private var campos: some View {
        VStack(spacing: 14) {
            campo("Odd que você pegou", texto: $oddTexto, destaque: true)
            if abaixoDoMinimo, let m = oddMin {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                    Text("Abaixo da odd mínima (\(Formato.odd(m)))")
                }
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Tema.pendente)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Tema.pendente.opacity(0.1)))
            }
            campo("Stake (R$)", texto: $stakeTexto, destaque: false)
            Text("Lucro já com 6% de comissão. O resultado (green ou red) entra sozinho no fim do dia.")
                .font(.system(size: 12)).foregroundStyle(Tema.secundario)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func campo(_ titulo: String, texto: Binding<String>, destaque: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(titulo).font(.system(size: 13, weight: .medium)).foregroundStyle(Tema.secundario)
            TextField("", text: texto)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.center)
                .font(.system(size: destaque ? 34 : 22, weight: .bold, design: .rounded))
                .foregroundStyle(Tema.texto)
                .frame(height: destaque ? 64 : 52)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(hex: "#0C0F12")))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(destaque ? Tema.green : Tema.borda, lineWidth: destaque ? 2 : 1))
        }
    }

    private func lerStake(_ t: String) -> Double? {
        let s = t.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard !s.isEmpty, s.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }),
              let v = Double(s), v.isFinite, v > 0, v <= 100_000 else { return nil }
        return v
    }

    private func salvar() {
        if naFila { fechar(); return }
        erro = nil
        var odd: Double?
        var stake: Double?
        if situacao == .peguei {
            guard let o = oddLida else { erro = "odd inválida"; return }
            guard let s = stakeLida else { erro = "stake inválida"; return }
            odd = o; stake = s
        }
        salvando = true
        Task {
            let r = await ambiente.marcar(id: entradaId, situacao: situacao, odd: odd, stake: stake)
            salvando = false
            switch r {
            case .enviada: fechar()
            case .naFila: naFila = true
            case .recusada(let msg):
                // "Não encontrada" só aparece quando o servidor respondeu 404 para este id.
                erro = msg == Repositorio.mensagemNaoEncontrada ? "Entrada não encontrada" : msg
            }
        }
    }
}
