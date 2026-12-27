import ARKCore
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

/// Sem token (ou token recusado) → TelaToken; senão, as 4 abas (só Hoje tem conteúdo por enquanto).
struct RaizView: View {
    @Environment(Ambiente.self) private var ambiente
    @Environment(\.scenePhase) private var fase
    @State private var aba: AbaApp = .hoje

    var body: some View {
        Group {
            if ambiente.token == nil || ambiente.precisaToken {
                TelaToken()
            } else {
                principal
            }
        }
        .task(id: ambiente.token) { await ambiente.atualizarTudo(dias: 30) }
        .onChange(of: fase) { _, nova in
            if nova == .active { Task { await ambiente.atualizarTudo() } }
        }
        .onChange(of: ambiente.rota, initial: true) { _, nova in
            guard nova != .nenhuma else { return }
            ambiente.abrir(rota: nova)
            ambiente.rota = .nenhuma
            if let pedida = ambiente.abaPedida {
                aba = pedida
                ambiente.abaPedida = nil
            }
        }
        .onChange(of: ambiente.abaPedida) { _, nova in
            if let pedida = nova {
                aba = pedida
                ambiente.abaPedida = nil
            }
        }
        .onOpenURL { ambiente.abrir(url: $0) }
    }

    private var principal: some View {
        ZStack(alignment: .bottom) {
            ZStack {
                Tema.fundo.ignoresSafeArea()
                RadialGradient(colors: [Color(hex: "#14301F"), Color(hex: "#0A0C0F"), Tema.fundo],
                               center: .top, startRadius: 0, endRadius: 520)
                    .ignoresSafeArea()
                conteudo
            }
            BarraAbasFlutuante(selecao: $aba)
                .padding(.bottom, 8)
        }
        .sheet(item: Binding(
            get: { ambiente.entradaAberta.map(IdEntrada.init) },
            set: { ambiente.entradaAberta = $0?.id }
        )) { item in
            Marcar(entradaId: item.id)
                .presentationDetents([.large])
                .presentationCornerRadius(Tema.cantoSheet)
                .presentationBackground(Color(hex: "#111418"))
        }
    }

    @ViewBuilder private var conteudo: some View {
        switch aba {
        case .hoje: Hoje()
        case .metricas: TelaMetricas()
        case .historico: Historico()
        case .ajustes: Ajustes()
        }
    }
}
