import ActivityKit
import ARKCore
import SwiftUI
import WidgetKit

private enum Cores {
    static func hex(_ s: String) -> Color {
        var n: UInt64 = 0
        Scanner(string: s.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&n)
        return Color(red: Double((n >> 16) & 0xFF) / 255, green: Double((n >> 8) & 0xFF) / 255,
                     blue: Double(n & 0xFF) / 255)
    }
    static let fundo = hex("#07080A")
    static let texto = hex("#F2F4F7")
    static let secundario = hex("#9BA3AF")
    static let sobreVerde = hex("#07130B")
    static let green = hex("#3DF07A")
    static func alerta(_ codigo: String) -> Color { hex(InfoAlerta.corHex(codigo)) }
}

private struct Selo: View {
    let alerta: String
    var body: some View {
        Text(alerta.isEmpty ? "?" : alerta)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(Cores.alerta(alerta))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Cores.alerta(alerta).opacity(0.16), in: Capsule())
    }
}

private struct ConteudoEntrada: View {
    let entradaId: String
    let estado: EntradaAttributes.ContentState

    private var confronto: String { "\(estado.casa ?? "?") x \(estado.fora ?? "?")" }
    private var placarMinuto: String { "\(Formato.placar(estado.placar)) · \(Formato.minuto(estado.minuto))" }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Selo(alerta: estado.alerta)
                Spacer()
                Text(estado.campeonato ?? "?").font(.caption).foregroundStyle(Cores.secundario).lineLimit(1)
            }
            Text(confronto).font(.headline).foregroundStyle(Cores.texto).lineLimit(1).minimumScaleFactor(0.7)
            Text(placarMinuto).font(.title3.bold()).foregroundStyle(Cores.texto)
            HStack {
                Text("entrar a partir de \(Formato.odd(estado.oddMin))")
                    .font(.subheadline).foregroundStyle(Cores.secundario)
                Spacer()
                if let url = URL(string: "arkalertas://entrada/\(entradaId)") {
                    Link(destination: url) {
                        Text("Marcar").font(.subheadline.weight(.bold))
                            .foregroundStyle(Cores.sobreVerde)
                            .padding(.horizontal, 16).padding(.vertical, 7)
                            .background(Cores.green, in: Capsule())
                    }
                }
            }
        }
    }
}

struct AtividadeEntrada: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: EntradaAttributes.self) { contexto in
            ConteudoEntrada(entradaId: contexto.attributes.entradaId, estado: contexto.state)
                .padding(16)
                .activityBackgroundTint(Cores.fundo)
                .activitySystemActionForegroundColor(Cores.texto)
        } dynamicIsland: { contexto in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    ConteudoEntrada(entradaId: contexto.attributes.entradaId, estado: contexto.state)
                }
            } compactLeading: {
                Text(String(contexto.state.alerta.prefix(1)))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Cores.alerta(contexto.state.alerta))
            } compactTrailing: {
                Text(Formato.placar(contexto.state.placar)).font(.system(size: 13, weight: .bold))
            } minimal: {
                Text(String(contexto.state.alerta.prefix(1)))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Cores.alerta(contexto.state.alerta))
            }
            .widgetURL(URL(string: "arkalertas://entrada/\(contexto.attributes.entradaId)"))
        }
    }
}
