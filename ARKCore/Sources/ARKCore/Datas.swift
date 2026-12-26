import Foundation

public enum Datas {
    /// Fuso fixo de Brasília. Nunca usar `TimeZone.current`.
    public static let fusoBrasilia: TimeZone = TimeZone(identifier: "America/Sao_Paulo")!

    private static let utc = TimeZone(secondsFromGMT: 0)!

    private static func calendarioBrasilia() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = fusoBrasilia
        cal.locale = Locale(identifier: "en_US_POSIX")
        return cal
    }

    private static func formatadorDia() -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = calendarioBrasilia()
        f.timeZone = fusoBrasilia
        f.dateFormat = "yyyy-MM-dd"
        return f
    }

    /// Lê "2026-12-26T18:04:12+00:00" com ou sem fração de segundo.
    public static func lerTimestamp(_ s: String) -> Date? {
        if let d = isoComFracao.date(from: s) { return d }
        if let d = isoSemFracao.date(from: s) { return d }
        // Alguns SDKs rejeitam 6 dígitos de fração: descarta a fração e tenta de novo.
        let semFracao = s.replacingOccurrences(of: "\\.\\d+", with: "", options: .regularExpression)
        guard semFracao != s else { return nil }
        return isoSemFracao.date(from: semFracao)
    }

    private static let isoComFracao: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let isoSemFracao: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    /// Escreve no formato do servidor: "YYYY-MM-DDTHH:MM:SS+00:00".
    public static func formatarTimestamp(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = utc
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'+00:00'"
        return f.string(from: d)
    }

    public static func diaBrasilia(_ d: Date) -> String {
        formatadorDia().string(from: d)
    }

    public static func somarDias(_ dia: String, _ n: Int) -> String {
        let f = formatadorDia()
        guard let base = f.date(from: dia),
              let novo = calendarioBrasilia().date(byAdding: .day, value: n, to: base) else { return dia }
        return f.string(from: novo)
    }
}
