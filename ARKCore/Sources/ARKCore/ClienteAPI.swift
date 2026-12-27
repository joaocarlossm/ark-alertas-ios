import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public protocol Transporte: Sendable {
    func enviar(_ req: URLRequest) async throws -> (Data, HTTPURLResponse)
}

public struct URLSessionTransporte: Transporte {
    private let sessao: URLSession

    /// Sessão efêmera (sem cache nem cookies) com prazo curto: em segundo plano o iOS dá ~30 s.
    public init(timeoutRequisicao: TimeInterval = 15, timeoutTotal: TimeInterval = 20) {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = timeoutRequisicao
        c.timeoutIntervalForResource = timeoutTotal
        sessao = URLSession(configuration: c)
    }

    public func enviar(_ req: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, resp) = try await sessao.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw ErroAPI.rede("resposta não HTTP") }
        return (data, http)
    }
}

/// Nenhum caso carrega o token.
public enum ErroAPI: Error, Equatable {
    case naoAutorizado, naoEncontrado, invalido(String), servidor(Int), rede(String)
}

public protocol APIARK: Sendable {
    func saude() async throws -> Saude
    func entradas(desde: String, ate: String) async throws -> [Entrada]
    func marcar(id: String, situacao: Situacao, odd: Double?, stake: Double?) async throws -> Entrada
    func resultado(id: String, placarFinal: String?) async throws -> Entrada
    func metricas(periodo: Periodo, data: String) async throws -> Metricas
    func config() async throws -> ConfigARK
    func salvarConfig(oddMin: [String: Double]?, stakePadrao: Double?) async throws -> ConfigARK
    func registrarDispositivo(token: String, tipo: String) async throws
    func enviarSessaoARK(cookie: String) async throws
    func testePush() async throws -> Bool
}

public enum Constantes {
    public static let base = URL(string: "https://159-223-172-110.sslip.io")!
}

public struct ClienteAPI: APIARK {
    private let base: URL
    private let token: String
    private let transporte: Transporte

    public init(base: URL, token: String, transporte: Transporte = URLSessionTransporte()) {
        self.base = base; self.token = token; self.transporte = transporte
    }

    // MARK: corpos (chaves explícitas: sem estratégia de snake_case, que mexeria nas chaves de oddMin)

    private struct CorpoMarcacao: Encodable {
        let situacao: Situacao
        let odd: Double?
        let stake: Double?
        // odd/stake nil são omitidos (encodeIfPresent sintetizado).
    }

    private struct CorpoResultado: Encodable {
        let placarFinal: String?
        enum CodingKeys: String, CodingKey { case placarFinal = "placar_final" }
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(placarFinal, forKey: .placarFinal) // inclui null explícito
        }
    }

    private struct CorpoConfig: Encodable {
        let oddMin: [String: Double]?
        let stakePadrao: Double?
        enum CodingKeys: String, CodingKey { case oddMin = "odd_min", stakePadrao = "stake_padrao" }
    }

    private struct CorpoDispositivo: Encodable { let token: String; let tipo: String }
    private struct CorpoSessao: Encodable { let cookie: String }
    private struct RespTeste: Decodable { let enviado: Bool }

    // MARK: rotas

    public func saude() async throws -> Saude {
        try await chamar("GET", ["saude"])
    }

    public func entradas(desde: String, ate: String) async throws -> [Entrada] {
        try await chamar("GET", ["entradas"], query: [("desde", desde), ("ate", ate)])
    }

    public func marcar(id: String, situacao: Situacao, odd: Double?, stake: Double?) async throws -> Entrada {
        try await chamar("PUT", ["entradas", id, "marcacao"],
                         corpo: CorpoMarcacao(situacao: situacao, odd: odd, stake: stake))
    }

    public func resultado(id: String, placarFinal: String?) async throws -> Entrada {
        try await chamar("PUT", ["entradas", id, "resultado"], corpo: CorpoResultado(placarFinal: placarFinal))
    }

    public func metricas(periodo: Periodo, data: String) async throws -> Metricas {
        try await chamar("GET", ["metricas"], query: [("periodo", periodo.rawValue), ("data", data)])
    }

    public func config() async throws -> ConfigARK {
        try await chamar("GET", ["config"])
    }

    public func salvarConfig(oddMin: [String: Double]?, stakePadrao: Double?) async throws -> ConfigARK {
        try await chamar("PUT", ["config"], corpo: CorpoConfig(oddMin: oddMin, stakePadrao: stakePadrao))
    }

    public func registrarDispositivo(token: String, tipo: String) async throws {
        let _: VazioOK = try await chamar("POST", ["dispositivos"], corpo: CorpoDispositivo(token: token, tipo: tipo))
    }

    public func enviarSessaoARK(cookie: String) async throws {
        let _: VazioOK = try await chamar("POST", ["ark", "sessao"], corpo: CorpoSessao(cookie: cookie))
    }

    public func testePush() async throws -> Bool {
        let r: RespTeste = try await chamar("POST", ["teste-push"])
        return r.enviado
    }

    private struct VazioOK: Decodable {}

    // MARK: núcleo

    private static let segmentoPermitido: CharacterSet = {
        var s = CharacterSet.urlPathAllowed
        s.remove(charactersIn: "/") // "/" dentro do id não pode virar separador de caminho
        return s
    }()

    private func montar(_ metodo: String, _ segmentos: [String], query: [(String, String)],
                        corpo: Data?) throws -> URLRequest {
        guard var c = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            throw ErroAPI.rede("URL base inválida")
        }
        var caminho = c.percentEncodedPath
        while caminho.hasSuffix("/") { caminho.removeLast() }
        for s in segmentos {
            let enc = s.addingPercentEncoding(withAllowedCharacters: Self.segmentoPermitido) ?? s
            caminho += "/" + enc
        }
        c.percentEncodedPath = caminho
        if !query.isEmpty { c.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) } }
        guard let url = c.url else { throw ErroAPI.rede("URL inválida") }
        var req = URLRequest(url: url)
        req.httpMethod = metodo
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let corpo {
            req.httpBody = corpo
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return req
    }

    private func chamar<T: Decodable>(_ metodo: String, _ segmentos: [String],
                                      query: [(String, String)] = [],
                                      corpo: (any Encodable)? = nil) async throws -> T {
        let dados: Data?
        if let corpo {
            do { dados = try JSONEncoder().encode(AnyEncodable(corpo)) }
            catch { throw ErroAPI.rede("corpo inválido") }
        } else { dados = nil }
        let req = try montar(metodo, segmentos, query: query, corpo: dados)

        let data: Data
        let resp: HTTPURLResponse
        do { (data, resp) = try await transporte.enviar(req) }
        catch let e as ErroAPI { throw e }
        catch is CancellationError { throw CancellationError() }
        catch let e as URLError where e.code == .cancelled { throw CancellationError() }
        catch { throw ErroAPI.rede(error.localizedDescription) }

        switch resp.statusCode {
        case 200..<300: break
        case 401: throw ErroAPI.naoAutorizado
        case 404: throw ErroAPI.naoEncontrado
        case 422: throw ErroAPI.invalido(Self.detalhe422(data))
        default: throw ErroAPI.servidor(resp.statusCode)
        }
        do { return try JSONDecoder.ark.decode(T.self, from: data) }
        catch { throw ErroAPI.rede("resposta ilegível") }
    }

    /// `detail` string → o texto; lista (ou qualquer outra forma) → "valor inválido".
    private static func detalhe422(_ data: Data) -> String {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let s = obj["detail"] as? String,
              !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return "valor inválido" }
        return s
    }
}

private struct AnyEncodable: Encodable {
    let base: any Encodable
    init(_ base: any Encodable) { self.base = base }
    func encode(to encoder: Encoder) throws { try base.encode(to: encoder) }
}
