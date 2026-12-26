import SwiftUI

@main
struct ARKAlertasApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var ambiente = Ambiente.compartilhado

    var body: some Scene {
        WindowGroup {
            RaizView()
                .environment(ambiente)
                .preferredColorScheme(.dark)
        }
    }
}

/// Sem token (ou token recusado) → TelaToken; senão, as 4 abas (vazias por enquanto).
struct RaizView: View {
    @Environment(Ambiente.self) private var ambiente
    @Environment(\.scenePhase) private var fase

    var body: some View {
        Group {
            if ambiente.token == nil || ambiente.precisaToken {
                TelaToken()
            } else {
                TabView {
                    aba("Hoje", "bolt.fill")
                    aba("Métricas", "chart.bar.fill")
                    aba("Histórico", "clock.fill")
                    aba("Ajustes", "gearshape.fill")
                }
            }
        }
        .task(id: ambiente.token) { await ambiente.atualizarTudo() }
        .onChange(of: fase) { _, nova in
            if nova == .active { Task { await ambiente.atualizarTudo() } }
        }
    }

    private func aba(_ titulo: String, _ icone: String) -> some View {
        ZStack {
            Color(red: 0x07 / 255, green: 0x08 / 255, blue: 0x0A / 255).ignoresSafeArea()
            Text(titulo).foregroundStyle(Color(red: 0xF2 / 255, green: 0xF4 / 255, blue: 0xF7 / 255))
        }
        .tabItem { Label(titulo, systemImage: icone) }
    }
}
