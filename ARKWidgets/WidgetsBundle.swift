import SwiftUI
import WidgetKit

@main
struct ARKWidgetsBundle: WidgetBundle {
    var body: some Widget {
        ARKWidgetProvisorio()
    }
}

struct EntradaProvisoria: TimelineEntry {
    let date: Date
}

struct ProvedorProvisorio: TimelineProvider {
    func placeholder(in context: Context) -> EntradaProvisoria {
        EntradaProvisoria(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (EntradaProvisoria) -> Void) {
        completion(EntradaProvisoria(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EntradaProvisoria>) -> Void) {
        completion(Timeline(entries: [EntradaProvisoria(date: .now)], policy: .never))
    }
}

/// Widget provisório "ARK" até o widget real chegar.
struct ARKWidgetProvisorio: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ARKProvisorio", provider: ProvedorProvisorio()) { _ in
            Text("ARK")
                .font(.title.bold())
                .foregroundStyle(Color(red: 0x3D / 255, green: 0xF0 / 255, blue: 0x7A / 255))
                .containerBackground(Color(red: 0x07 / 255, green: 0x08 / 255, blue: 0x0A / 255), for: .widget)
        }
        .configurationDisplayName("ARK")
        .description("Widget provisório do ARK Alertas.")
        .supportedFamilies([.systemSmall])
    }
}
