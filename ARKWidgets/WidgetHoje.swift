import ARKCore
import SwiftUI
import WidgetKit

private func corWidget(_ s: String) -> Color {
    var n: UInt64 = 0
    Scanner(string: s.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&n)
    return Color(red: Double((n >> 16) & 0xFF) / 255, green: Double((n >> 8) & 0xFF) / 255,
                 blue: Double(n & 0xFF) / 255)
}

/// Contagem de hoje; nil = sem token ou sem rede (mostra "–").
struct EntradaWidgetHoje: TimelineEntry {
    let date: Date
    let total: Int?
    let aMarcar: Int?
}

struct ProvedorHoje: TimelineProvider {
    func placeholder(in context: Context) -> EntradaWidgetHoje {
        EntradaWidgetHoje(date: .now, total: 0, aMarcar: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (EntradaWidgetHoje) -> Void) {
        if context.isPreview {
            completion(EntradaWidgetHoje(date: .now, total: 3, aMarcar: 1))
            return
        }
        Task { completion(await carregar()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EntradaWidgetHoje>) -> Void) {
        Task {
            let entrada = await carregar()
            // Uma requisição por atualização; nunca mais de uma a cada 15 min.
            let proxima = Date().addingTimeInterval(15 * 60)
            completion(Timeline(entries: [entrada], policy: .after(proxima)))
        }
    }

    private func carregar() async -> EntradaWidgetHoje {
        let agora = Date()
        guard let token = Chaveiro.ler() else { return EntradaWidgetHoje(date: agora, total: nil, aMarcar: nil) }
        let dia = Datas.diaBrasilia(agora)
        do {
            let lista = try await ClienteAPI(base: Constantes.base, token: token).entradas(desde: dia, ate: dia)
            return EntradaWidgetHoje(date: agora, total: lista.count,
                                     aMarcar: lista.filter(\.pendenteMarcacao).count)
        } catch {
            return EntradaWidgetHoje(date: agora, total: nil, aMarcar: nil)
        }
    }
}

struct VisaoWidgetHoje: View {
    @Environment(\.widgetFamily) private var familia
    let entrada: EntradaWidgetHoje

    private var total: String { entrada.total.map(String.init) ?? "–" }
    private var aMarcar: String { entrada.aMarcar.map(String.init) ?? "–" }

    var body: some View {
        switch familia {
        case .accessoryCircular:
            VStack(spacing: 0) {
                Text(total).font(.title3.bold())
                Text("a marcar \(aMarcar)").font(.system(size: 8)).minimumScaleFactor(0.6).lineLimit(1)
            }
            .containerBackground(.fill.tertiary, for: .widget)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("ARK Alertas").font(.caption2.weight(.semibold))
                Text("Hoje: \(total) · a marcar: \(aMarcar)").font(.footnote).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(.fill.tertiary, for: .widget)
        default:
            VStack(alignment: .leading, spacing: 6) {
                Text("ARK Alertas").font(.caption.weight(.semibold)).foregroundStyle(corWidget("#9BA3AF"))
                Text("Hoje: \(total)").font(.title2.bold()).foregroundStyle(corWidget("#3DF07A"))
                Text("a marcar: \(aMarcar)").font(.subheadline.weight(.semibold))
                    .foregroundStyle(corWidget("#FFB547"))
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(corWidget("#07080A"), for: .widget)
        }
    }
}

struct WidgetHoje: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ARKWidgetHoje", provider: ProvedorHoje()) { entrada in
            VisaoWidgetHoje(entrada: entrada)
        }
        .configurationDisplayName("Hoje")
        .description("Entradas de hoje e quantas faltam marcar.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .systemSmall])
    }
}
