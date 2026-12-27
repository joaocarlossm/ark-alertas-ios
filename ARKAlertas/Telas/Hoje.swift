import ARKCore
import SwiftUI

struct Hoje: View {
    @Environment(Ambiente.self) private var ambiente

    private var ordenadas: [Entrada] {
        let todas = ambiente.entradasHoje
        return todas.filter(\.pendenteMarcacao) + todas.filter { !$0.pendenteMarcacao }
    }

    private var lucroDia: Double { ambiente.entradasHoje.compactMap { $0.lucro() }.reduce(0, +) }
    private var aMarcar: Int { ambiente.entradasHoje.filter(\.pendenteMarcacao).count }
    private var greens: Int { ambiente.entradasHoje.filter { $0.resultado == .green }.count }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                cabecalho
                faixas
                if let aviso = ambiente.aviso {
                    Text(aviso)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tema.pendente)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .onTapGesture { ambiente.aviso = nil }
                }
                if ordenadas.isEmpty {
                    Text("Nenhuma entrada hoje ainda.")
                        .font(.system(size: 14))
                        .foregroundStyle(Tema.secundario)
                        .padding(.top, 40)
                } else {
                    ForEach(ordenadas) { CardEntrada(entrada: $0) }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 120)
        }
        .refreshable { await ambiente.atualizarTudo() }
        .scrollIndicators(.hidden)
        .task { await ambiente.recarregarEntradas() }
    }

    private var cabecalho: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(dataTexto)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tema.secundario)
                Text("Hoje")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(Tema.texto)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) {
                bloco("\(aMarcar)", "a marcar", Tema.pendente)
                bloco("\(greens)", "greens", Tema.green)
                bloco(Formato.dinheiro(lucroDia), "lucro do dia",
                      lucroDia < 0 ? Tema.red : (lucroDia > 0 ? Tema.green : Tema.texto))
            }
        }
    }

    private func bloco(_ valor: String, _ rotulo: String, _ cor: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(valor)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(cor)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(rotulo).font(.system(size: 11)).foregroundStyle(Tema.secundario)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Tema.card))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Tema.borda, lineWidth: 1))
    }

    @ViewBuilder private var faixas: some View {
        if let s = ambiente.saude {
            if !s.arkSessaoValida {
                faixa("Sessão do ARKbancada expirou — reconectar", cor: Tema.red) {
                    ambiente.abrir(rota: .reconectarARK)
                }
            }
            if !s.listenerVivo {
                faixa("Leitor de alertas parado", cor: Tema.pendente)
            }
        }
    }

    @ViewBuilder
    private func faixa(_ texto: String, cor: Color, acao: (() -> Void)? = nil) -> some View {
        if let acao {
            Button(action: acao) { corpoFaixa(texto, cor: cor) }.buttonStyle(.plain)
        } else {
            corpoFaixa(texto, cor: cor)
        }
    }

    private func corpoFaixa(_ texto: String, cor: Color) -> some View {
        Text(texto)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(cor)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(cor.opacity(0.12)))
    }

    private var dataTexto: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.timeZone = Datas.fusoBrasilia
        f.dateFormat = "EEEE, d 'de' MMMM"
        let t = f.string(from: Date())
        return t.prefix(1).uppercased() + t.dropFirst()
    }
}
