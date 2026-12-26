import ARKCore
import SwiftUI

/// Seletor de data em dias de Brasília. `dia` é "YYYY-MM-DD".
struct SeletorDia: View {
    @Binding var dia: String

    private static var calendario: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = Datas.fusoBrasilia
        c.locale = Locale(identifier: "pt_BR")
        return c
    }

    private var data: Binding<Date> {
        Binding(
            get: {
                let p = dia.split(separator: "-").compactMap { Int($0) }
                guard p.count == 3,
                      let d = Self.calendario.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
                else { return Date() }
                return d
            },
            set: { dia = Datas.diaBrasilia($0) }
        )
    }

    var body: some View {
        DatePicker("Dia", selection: data, in: ...Date(), displayedComponents: .date)
            .labelsHidden()
            .datePickerStyle(.compact)
            .environment(\.calendar, Self.calendario)
            .environment(\.timeZone, Datas.fusoBrasilia)
            .environment(\.locale, Locale(identifier: "pt_BR"))
            .tint(Tema.green)
    }
}

enum TextoDia {
    /// "Sábado, 26 de dezembro" (dia de Brasília).
    static func longo(_ dia: String) -> String {
        guard let d = data(dia) else { return dia }
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.timeZone = Datas.fusoBrasilia
        f.dateFormat = "EEEE, d 'de' MMMM"
        let t = f.string(from: d)
        return t.prefix(1).uppercased() + t.dropFirst()
    }

    static func mes(_ dia: String) -> String {
        guard let d = data(dia) else { return dia }
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.timeZone = Datas.fusoBrasilia
        f.dateFormat = "MMMM 'de' yyyy"
        let t = f.string(from: d)
        return t.prefix(1).uppercased() + t.dropFirst()
    }

    private static func data(_ dia: String) -> Date? {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = Datas.fusoBrasilia
        let p = dia.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return c.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }
}
