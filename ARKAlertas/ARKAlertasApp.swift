import SwiftUI

@main
struct ARKAlertasApp: App {
    var body: some Scene {
        WindowGroup {
            TelaProvisoria()
        }
    }
}

/// Tela provisória até as telas reais chegarem.
struct TelaProvisoria: View {
    var body: some View {
        ZStack {
            Color(red: 0x07 / 255, green: 0x08 / 255, blue: 0x0A / 255)
                .ignoresSafeArea()
            Text("ARK Alertas")
                .font(.largeTitle.bold())
                .foregroundStyle(Color(red: 0x3D / 255, green: 0xF0 / 255, blue: 0x7A / 255))
        }
    }
}
