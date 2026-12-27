import ARKCore
import SwiftUI

struct CardEntrada: View {
    @Environment(Ambiente.self) private var ambiente
    let entrada: Entrada
    @State private var enviando = false

    private var cor: Color { Tema.corAlerta(entrada.alerta) }

    var body: some View {
        VStack(spacing: 14) {
            HStack(alignment: .center) {
                lado(url: entrada.escudoCasa, nome: entrada.casa)
                centro
                lado(url: entrada.escudoFora, nome: entrada.fora)
            }
            if let campeonato = entrada.campeonato, !campeonato.isEmpty {
                Text(campeonato)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tema.secundario)
                    .lineLimit(1)
            }
            rodape
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: Tema.cantoCard, style: .continuous).fill(Tema.card))
        .overlay(
            RoundedRectangle(cornerRadius: Tema.cantoCard, style: .continuous)
                .stroke(entrada.pendenteMarcacao ? cor.opacity(0.55) : Tema.borda, lineWidth: 1)
        )
        // Toque no card abre Marcar (também para corrigir marcação); os botões rápidos têm prioridade.
        .contentShape(RoundedRectangle(cornerRadius: Tema.cantoCard, style: .continuous))
        .onTapGesture { ambiente.entradaAberta = entrada.id }
    }

    private func lado(url: URL?, nome: String?) -> some View {
        VStack(spacing: 6) {
            Escudo(url: url, nome: nome, cor: cor)
            Text(nome ?? "?")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Tema.texto)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var centro: some View {
        VStack(spacing: 4) {
            Text(Formato.placar(entrada.placarAviso))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(Tema.texto)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(Formato.minuto(entrada.minuto))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Tema.secundario)
            SeloAlerta(codigo: entrada.alerta)
        }
        .fixedSize()
    }

    @ViewBuilder private var rodape: some View {
        if entrada.pendenteMarcacao {
            HStack(spacing: 8) {
                botao("Peguei", destaque: true) { ambiente.entradaAberta = entrada.id }
                botao("Não peguei") { rapido(.naoPeguei) }
                botao("Não deu tempo") { rapido(.semTempo) }
            }
            .disabled(enviando)
        } else {
            marcada
        }
    }

    private func botao(_ titulo: String, destaque: Bool = false, acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            Text(titulo)
                .font(.system(size: 13, weight: .bold))
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity).frame(height: 44)
                .foregroundStyle(destaque ? Tema.sobreVerde : Tema.texto)
                .background(Capsule().fill(destaque ? Tema.green : Tema.cardAlto))
        }
        .buttonStyle(.plain)
    }

    private func rapido(_ situacao: Situacao) {
        enviando = true
        Task {
            let r = await ambiente.marcar(id: entrada.id, situacao: situacao, odd: nil, stake: nil)
            switch r {
            case .recusada(let msg): ambiente.mostrarAviso(msg)
            case .naFila: ambiente.mostrarAviso("Sem conexão — será enviado depois")
            case .enviada: break
            }
            enviando = false
        }
    }

    private var marcada: some View {
        HStack(spacing: 8) {
            ChipPilula(texto: rotulo(entrada.situacao), cor: Tema.secundario)
            if entrada.situacao == .peguei, let odd = entrada.odd {
                ChipPilula(texto: "odd " + Formato.odd(odd), cor: Tema.secundario)
            }
            Spacer(minLength: 0)
            if entrada.situacao == .peguei { resultado } else { situacaoSemAposta }
        }
    }

    private func rotulo(_ s: Situacao?) -> String {
        switch s {
        case .peguei: return "Peguei"
        case .naoPeguei: return "Não peguei"
        case .semTempo: return "Não deu tempo"
        case nil: return "?"
        }
    }

    @ViewBuilder private var situacaoSemAposta: some View {
        switch entrada.estadoResultado(agora: Date()) {
        case .green: ChipPilula(texto: "green", cor: Tema.green)
        case .red: ChipPilula(texto: "red", cor: Tema.red)
        case .aConferir: ChipPilula(texto: "a conferir", cor: Tema.secundario)
        case .aguardando: ChipPilula(texto: "aguardando", cor: Tema.pendente)
        }
    }

    @ViewBuilder private var resultado: some View {
        switch entrada.estadoResultado(agora: Date()) {
        case .green:
            Text(entrada.lucro().map(Formato.dinheiro) ?? "green")
                .font(.system(size: 15, weight: .bold)).foregroundStyle(Tema.green)
        case .red:
            Text(entrada.lucro().map(Formato.dinheiro) ?? "red")
                .font(.system(size: 15, weight: .bold)).foregroundStyle(Tema.red)
        case .aConferir: ChipPilula(texto: "a conferir", cor: Tema.secundario)
        case .aguardando: ChipPilula(texto: "aguardando", cor: Tema.pendente)
        }
    }
}
