import ARKCore
import SwiftUI

extension Color {
    /// "#RRGGBB" ou "RRGGBB"; inválido vira cinza.
    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var n: UInt64 = 0
        guard s.count == 6, Scanner(string: s).scanHexInt64(&n) else {
            self = Color(red: 0.6, green: 0.64, blue: 0.69)
            return
        }
        self.init(red: Double((n >> 16) & 0xFF) / 255,
                  green: Double((n >> 8) & 0xFF) / 255,
                  blue: Double(n & 0xFF) / 255)
    }
}

enum Tema {
    static let fundo = Color(hex: "#07080A")
    static let card = Color(hex: "#12151A")
    static let cardAlto = Color(hex: "#171A20")
    static let borda = Color(hex: "#23272E")
    static let texto = Color(hex: "#F2F4F7")
    static let secundario = Color(hex: "#9BA3AF")
    static let green = Color(hex: "#3DF07A")
    static let red = Color(hex: "#FF6B70")
    static let pendente = Color(hex: "#FFB547")
    static let sobreVerde = Color(hex: "#07130B")

    static let cantoCard: CGFloat = 26
    static let cantoSheet: CGFloat = 32

    static func corAlerta(_ codigo: String) -> Color { Color(hex: InfoAlerta.corHex(codigo)) }
}
