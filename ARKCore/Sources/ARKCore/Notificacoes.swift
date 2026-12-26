import Foundation

public enum RotaNotificacao: Equatable, Sendable {
    case entrada(String), reconectarARK, saude, nenhuma

    public static func de(_ userInfo: [AnyHashable: Any]) -> RotaNotificacao {
        if let id = userInfo["entrada_id"] as? String, !id.isEmpty { return .entrada(id) }
        switch userInfo["tipo"] as? String {
        case "ark_sessao": return .reconectarARK
        case "leitor_parado": return .saude
        default: return .nenhuma
        }
    }
}

public enum AcaoNotificacao: String, CaseIterable, Sendable {
    case peguei = "PEGUEI", naoPeguei = "NAO_PEGUEI", semTempo = "SEM_TEMPO"

    public var situacao: Situacao {
        switch self {
        case .peguei: return .peguei
        case .naoPeguei: return .naoPeguei
        case .semTempo: return .semTempo
        }
    }

    public var titulo: String {
        switch self {
        case .peguei: return "Peguei"
        case .naoPeguei: return "Não peguei"
        case .semTempo: return "Não deu tempo"
        }
    }
}

public enum Push {
    public static let categoria = "ENTRADA"

    public static func hex(_ token: Data) -> String {
        token.map { String(format: "%02x", $0) }.joined()
    }
}

public enum CookieARK {
    /// "n=v; n2=v2". Descarta pares inválidos para cabeçalho; nil se nada sobrar.
    public static func montar(_ pares: [(nome: String, valor: String)]) -> String? {
        func ascii(_ s: String) -> Bool { s.unicodeScalars.allSatisfy { $0.value >= 0x20 && $0.value <= 0x7e } }
        let ok = pares.filter { p in
            !p.nome.isEmpty && !p.nome.contains(";") && !p.nome.contains("=")
                && ascii(p.nome) && ascii(p.valor)
        }.map { "\($0.nome)=\($0.valor)" }
        return ok.isEmpty ? nil : ok.joined(separator: "; ")
    }
}
