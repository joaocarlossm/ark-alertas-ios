import ARKCore
import UIKit
import UserNotifications

/// O sistema chama `completionHandler` de qualquer thread; este invólucro só o repassa uma vez.
private final class Fim: @unchecked Sendable {
    private let trava = NSLock()
    private var f: (() -> Void)?
    init(_ f: @escaping () -> Void) { self.f = f }
    func chamar() {
        trava.lock(); let g = f; f = nil; trava.unlock()
        g?()
    }
}

@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    private var tarefaLive: Task<Void, Never>?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let centro = UNUserNotificationCenter.current()
        centro.delegate = self
        centro.setNotificationCategories([categoria()])
        tarefaLive = AtividadesAoVivo.observar(Ambiente.compartilhado)
        Task { @MainActor in
            _ = try? await centro.requestAuthorization(options: [.alert, .sound, .badge, .timeSensitive])
            UIApplication.shared.registerForRemoteNotifications()
        }
        return true
    }

    private func categoria() -> UNNotificationCategory {
        let acoes = AcaoNotificacao.allCases.map { a in
            // "Peguei" abre o app (pede odd/stake); as outras duas marcam em segundo plano, sem desbloquear.
            UNNotificationAction(identifier: a.rawValue, title: a.titulo,
                                 options: a == .peguei ? [.foreground] : [])
        }
        return UNNotificationCategory(identifier: Push.categoria, actions: acoes,
                                      intentIdentifiers: [], options: [])
    }

    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Ambiente.compartilhado.registrarToken(Push.hex(deviceToken), tipo: "alerta")
    }

    func application(_ application: UIApplication,
                     didFailToRegisterForRemoteNotificationsWithError error: Error) {
        // Sem push neste aparelho (ex.: simulador); nada a fazer.
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let c = notification.request.content
        let entradaId = c.userInfo["entrada_id"] as? String
        let titulo = c.title, corpo = c.body
        if let entradaId, !entradaId.isEmpty {
            // Push com o app aberto: traz a lista (e a fila) para o estado do servidor.
            Task { @MainActor in
                Ambiente.compartilhado.guardarResumo(id: entradaId, titulo: titulo, corpo: corpo)
                await Ambiente.compartilhado.atualizarTudo()
            }
        }
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        let rota = RotaNotificacao.de(userInfo)
        let entradaId = userInfo["entrada_id"] as? String
        let acao = response.actionIdentifier
        let c = response.notification.request.content
        let titulo = c.title, corpo = c.body
        let fim = Fim(completionHandler)
        Task { @MainActor in
            if let entradaId { Ambiente.compartilhado.guardarResumo(id: entradaId, titulo: titulo, corpo: corpo) }
            await self.tratar(acao: acao, entradaId: entradaId, rota: rota)
            fim.chamar()
        }
        // Rede lenta: libera o sistema dentro do orçamento (o trabalho já está salvo na fila).
        Task {
            try? await Task.sleep(nanoseconds: 25_000_000_000)
            fim.chamar()
        }
    }

    private func avisarNaoRegistrada(entradaId: String) async {
        let c = UNMutableNotificationContent()
        c.title = "Marcação não registrada"
        c.body = "Abra o ARK Alertas para marcar esta entrada."
        c.sound = .default
        c.userInfo = ["entrada_id": entradaId]
        let req = UNNotificationRequest(identifier: "nao-registrada-\(entradaId)", content: c, trigger: nil)
        try? await UNUserNotificationCenter.current().add(req)
    }

    private func tratar(acao: String, entradaId: String?, rota: RotaNotificacao) async {
        let ambiente = Ambiente.compartilhado
        if let a = AcaoNotificacao(rawValue: acao), a != .peguei {
            guard let id = entradaId else { return }
            guard ambiente.repositorio != nil else {
                await avisarNaoRegistrada(entradaId: id)
                return
            }
            // Ambiente.marcar encerra a Live Activity, recarrega a lista e avisa o widget.
            let r = await ambiente.marcar(id: id, situacao: a.situacao, odd: nil, stake: nil)
            switch r {
            case .enviada: await ambiente.enviarFila()   // rede ok: aproveita para esvaziar a fila
            case .naFila: break
            case .recusada: await avisarNaoRegistrada(entradaId: id)
            }
            return
        }
        if acao == UNNotificationDefaultActionIdentifier || acao == AcaoNotificacao.peguei.rawValue {
            ambiente.rota = rota
        }
    }
}
