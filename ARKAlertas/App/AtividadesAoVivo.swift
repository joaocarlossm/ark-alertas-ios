import ActivityKit
import ARKCore
import Foundation

enum AtividadesAoVivo {
    /// Registra no servidor o token que permite iniciar Live Activity por push.
    @MainActor
    static func observar(_ ambiente: Ambiente) -> Task<Void, Never> {
        Task { @MainActor in
            for await dados in Activity<EntradaAttributes>.pushToStartTokenUpdates {
                ambiente.registrarToken(Push.hex(dados), tipo: "live_start")
            }
        }
    }

    static func encerrar(entradaId: String) async {
        for atividade in Activity<EntradaAttributes>.activities
        where atividade.attributes.entradaId == entradaId {
            await atividade.end(nil, dismissalPolicy: .immediate)
        }
    }
}
