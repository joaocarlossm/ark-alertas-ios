import Foundation

public enum Situacao: String, Codable, Sendable, CaseIterable {
    case peguei
    case naoPeguei = "nao_peguei"
    case semTempo = "sem_tempo"
}

public enum Resultado: String, Codable, Sendable { case green, red }

public enum EstadoResultado: Equatable, Sendable { case aguardando, aConferir, green, red }

public enum Periodo: String, Sendable { case dia, mes }

public struct Entrada: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var alerta: String
    public var casa: String?
    public var fora: String?
    public var campeonato: String?
    public var minuto: Int?
    public var golsAviso: Int?
    public var placarAviso: String?
    public var enviadoEm: Date
    public var placarFinal: String?
    public var resultado: Resultado?
    public var situacao: Situacao?
    public var odd: Double?
    public var stake: Double?
    public var marcadoEm: Date?
    public var escudoCasa: URL?
    public var escudoFora: URL?

    public init(id: String, alerta: String, casa: String? = nil, fora: String? = nil,
                campeonato: String? = nil, minuto: Int? = nil, golsAviso: Int? = nil,
                placarAviso: String? = nil, enviadoEm: Date, placarFinal: String? = nil,
                resultado: Resultado? = nil, situacao: Situacao? = nil, odd: Double? = nil,
                stake: Double? = nil, marcadoEm: Date? = nil,
                escudoCasa: URL? = nil, escudoFora: URL? = nil) {
        self.id = id; self.alerta = alerta; self.casa = casa; self.fora = fora
        self.campeonato = campeonato; self.minuto = minuto; self.golsAviso = golsAviso
        self.placarAviso = placarAviso; self.enviadoEm = enviadoEm; self.placarFinal = placarFinal
        self.resultado = resultado; self.situacao = situacao; self.odd = odd; self.stake = stake
        self.marcadoEm = marcadoEm; self.escudoCasa = escudoCasa; self.escudoFora = escudoFora
    }

    enum CodingKeys: String, CodingKey {
        case id, alerta, casa, fora, campeonato, minuto, golsAviso, placarAviso, enviadoEm
        case placarFinal, resultado, situacao, odd, stake, marcadoEm, escudoCasa, escudoFora
    }

    /// Escudo é cosmético: URL inválida vira nil em vez de derrubar a decodificação.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        alerta = try c.decode(String.self, forKey: .alerta)
        casa = try c.decodeIfPresent(String.self, forKey: .casa)
        fora = try c.decodeIfPresent(String.self, forKey: .fora)
        campeonato = try c.decodeIfPresent(String.self, forKey: .campeonato)
        minuto = try c.decodeIfPresent(Int.self, forKey: .minuto)
        golsAviso = try c.decodeIfPresent(Int.self, forKey: .golsAviso)
        placarAviso = try c.decodeIfPresent(String.self, forKey: .placarAviso)
        enviadoEm = try c.decode(Date.self, forKey: .enviadoEm)
        placarFinal = try c.decodeIfPresent(String.self, forKey: .placarFinal)
        resultado = try c.decodeIfPresent(Resultado.self, forKey: .resultado)
        situacao = try c.decodeIfPresent(Situacao.self, forKey: .situacao)
        odd = try c.decodeIfPresent(Double.self, forKey: .odd)
        stake = try c.decodeIfPresent(Double.self, forKey: .stake)
        marcadoEm = try c.decodeIfPresent(Date.self, forKey: .marcadoEm)
        escudoCasa = Self.urlTolerante((try? c.decodeIfPresent(String.self, forKey: .escudoCasa)) ?? nil)
        escudoFora = Self.urlTolerante((try? c.decodeIfPresent(String.self, forKey: .escudoFora)) ?? nil)
    }

    private static func urlTolerante(_ s: String?) -> URL? {
        guard let s, !s.isEmpty else { return nil }
        return URL(string: s)
    }

    public var pendenteMarcacao: Bool { situacao == nil }

    public func estadoResultado(agora: Date) -> EstadoResultado {
        switch resultado {
        case .green: return .green
        case .red: return .red
        case nil: return agora.timeIntervalSince(enviadoEm) > 24 * 3600 ? .aConferir : .aguardando
        }
    }

    /// peguei+green: stake×(odd−1)×0,94; peguei+red: −stake; senão nil.
    public func lucro() -> Double? {
        guard situacao == .peguei, let stake else { return nil }
        switch resultado {
        case .green:
            guard let odd else { return nil }
            return stake * (odd - 1) * 0.94
        case .red: return -stake
        case nil: return nil
        }
    }
}

public struct Saude: Codable, Sendable, Equatable {
    public var ok: Bool
    public var ultimoAlertaEm: Date?
    public var listenerBatida: Date?
    public var listenerVivo: Bool
    public var arkSessaoValida: Bool

    public init(ok: Bool, ultimoAlertaEm: Date? = nil, listenerBatida: Date? = nil,
                listenerVivo: Bool, arkSessaoValida: Bool) {
        self.ok = ok; self.ultimoAlertaEm = ultimoAlertaEm; self.listenerBatida = listenerBatida
        self.listenerVivo = listenerVivo; self.arkSessaoValida = arkSessaoValida
    }
}

public struct Grupo: Codable, Sendable, Equatable {
    public var recebidas: Int
    public var greens: Int
    public var reds: Int
    public var aConferir: Int
    public var semResultado: Int
    public var acerto: Double?
    public var pegas: Int
    public var pegasGreens: Int
    public var acertoPegas: Double?
    public var oddMedia: Double?
    public var lucro: Double
    public var roi: Double?
    public var naoPeguei: Int
    public var semTempo: Int
    public var pendentes: Int

    public init(recebidas: Int = 0, greens: Int = 0, reds: Int = 0, aConferir: Int = 0,
                semResultado: Int = 0, acerto: Double? = nil, pegas: Int = 0, pegasGreens: Int = 0,
                acertoPegas: Double? = nil, oddMedia: Double? = nil, lucro: Double = 0,
                roi: Double? = nil, naoPeguei: Int = 0, semTempo: Int = 0, pendentes: Int = 0) {
        self.recebidas = recebidas; self.greens = greens; self.reds = reds
        self.aConferir = aConferir; self.semResultado = semResultado; self.acerto = acerto
        self.pegas = pegas; self.pegasGreens = pegasGreens; self.acertoPegas = acertoPegas
        self.oddMedia = oddMedia; self.lucro = lucro; self.roi = roi
        self.naoPeguei = naoPeguei; self.semTempo = semTempo; self.pendentes = pendentes
    }
}

public struct Metricas: Codable, Sendable, Equatable {
    public var total: Grupo
    public var porAlerta: [String: Grupo]

    public init(total: Grupo, porAlerta: [String: Grupo]) {
        self.total = total; self.porAlerta = porAlerta
    }
}

public struct ConfigARK: Codable, Sendable, Equatable {
    public var oddMin: [String: Double]
    public var stakePadrao: Double

    public init(oddMin: [String: Double], stakePadrao: Double) {
        self.oddMin = oddMin; self.stakePadrao = stakePadrao
    }
}

extension JSONDecoder {
    /// snake_case + timestamps do servidor (com ou sem fração de segundo).
    public static var ark: JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let s = try c.decode(String.self)
            guard let data = Datas.lerTimestamp(s) else {
                throw DecodingError.dataCorruptedError(in: c, debugDescription: "Timestamp inválido: \(s)")
            }
            return data
        }
        return d
    }
}

extension JSONEncoder {
    public static var ark: JSONEncoder {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        e.dateEncodingStrategy = .custom { date, encoder in
            var c = encoder.singleValueContainer()
            try c.encode(Datas.formatarTimestamp(date))
        }
        return e
    }
}
