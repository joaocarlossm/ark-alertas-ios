import Foundation

public enum Formato {
    private static func decimal(_ v: Double, casas: Int) -> String {
        String(format: "%.\(casas)f", v).replacingOccurrences(of: ".", with: ",")
    }

    public static func odd(_ v: Double?) -> String {
        guard let v else { return "?" }
        return decimal(v, casas: 2)
    }

    public static func dinheiro(_ v: Double) -> String {
        let texto = decimal(abs(v), casas: 2)
        if texto == "0,00" { return "R$ 0,00" }
        return (v > 0 ? "+" : "\u{2212}") + "R$ " + texto
    }

    public static func percentual(_ v: Double?) -> String {
        guard let v else { return "–" }
        return decimal(v * 100, casas: 1) + "%"
    }

    public static func placar(_ v: String?) -> String {
        guard let v, !v.isEmpty else { return "?" }
        return v.replacingOccurrences(of: "-", with: "x")
    }

    public static func minuto(_ v: Int?) -> String {
        guard let v else { return "?" }
        return "\(v)'"
    }

    public static func iniciais(_ time: String?) -> String {
        guard let time else { return "?" }
        let palavras = time.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard let primeira = palavras.first else { return "?" }
        if palavras.count == 1 { return String(primeira.prefix(3)).uppercased() }
        return (String(primeira.prefix(1)) + String(palavras[1].prefix(2))).uppercased()
    }

    /// Aceita vírgula ou ponto; só valores > 1 e ≤ 1000.
    public static func lerOdd(_ texto: String) -> Double? {
        let t = texto.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard !t.isEmpty, t.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }),
              let v = Double(t), v.isFinite, v > 1, v <= 1000 else { return nil }
        return v
    }

    public static func acertoEmpate(odd: Double) -> Double {
        1 / (1 + (odd - 1) * 0.94)
    }
}
