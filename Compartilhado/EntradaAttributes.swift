import ActivityKit
import Foundation

// Contrato §4.2: os nomes precisam ser exatamente estes (a Apple decodifica pelo nome).
struct EntradaAttributes: ActivityAttributes {
    var entradaId: String
    struct ContentState: Codable, Hashable {
        var casa: String?        // null se o alerta veio incompleto
        var fora: String?
        var placar: String       // sempre texto: "0x0", ou "?" se faltou
        var minuto: Int?
        var alerta: String
        var oddMin: Double
        var campeonato: String?
    }
}
