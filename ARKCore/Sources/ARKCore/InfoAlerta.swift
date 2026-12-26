public enum InfoAlerta {
    public static let ordem: [String] = ["TRIPLEX", "OVER", "ZEBRA"]

    public static func nome(_ codigo: String) -> String {
        switch codigo {
        case "TRIPLEX": return "TRIPLEX"
        case "OVER": return "Over Gols"
        case "ZEBRA": return "Zebra expulsa"
        default: return codigo
        }
    }

    public static func corHex(_ codigo: String) -> String {
        switch codigo {
        case "TRIPLEX": return "#3DF07A"
        case "OVER": return "#A9A6FF"
        case "ZEBRA": return "#FFB547"
        default: return "#9BA3AF"
        }
    }
}
