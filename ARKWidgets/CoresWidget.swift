import ARKCore
import SwiftUI

/// Paleta e conversão hex→Color compartilhadas pelo widget e pela Live Activity.
enum CoresWidget {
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
    static let pendente = hex("#FFB547")

    static func alerta(_ codigo: String) -> Color { hex(InfoAlerta.corHex(codigo)) }
}
