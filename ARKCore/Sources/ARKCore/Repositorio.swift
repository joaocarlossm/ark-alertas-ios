import Foundation

public struct MarcacaoPendente: Codable, Equatable, Sendable {
    public var id: String
    public var situacao: Situacao
    public var odd: Double?
    public var stake: Double?
    public var criadaEm: Date

    public init(id: String, situacao: Situacao, odd: Double?, stake: Double?, criadaEm: Date) {
        self.id = id; self.situacao = situacao; self.odd = odd; self.stake = stake; self.criadaEm = criadaEm
    }
}

public enum ResultadoMarcacao: Equatable, Sendable {
    case enviada(Entrada), naFila, recusada(String)
}

public actor Repositorio {
    private let api: APIARK
    private let armazenamento: Armazenamento
    private let agora: @Sendable () -> Date

    private static let arquivoCache = "entradas.json"
    private static let arquivoFila = "fila.json"
    private static let diasDeCache = 60

    public init(api: APIARK, armazenamento: Armazenamento,
                agora: @escaping @Sendable () -> Date = { Date() }) {
        self.api = api; self.armazenamento = armazenamento; self.agora = agora
    }

    // MARK: leitura

    public func entradas() -> [Entrada] {
        let fila = Dictionary(lerFila().map { ($0.id, $0) }, uniquingKeysWith: { _, novo in novo })
        return lerCache().map { e in
            guard let p = fila[e.id] else { return e }
            var m = e
            m.situacao = p.situacao; m.odd = p.odd; m.stake = p.stake
            return m
        }.sorted { $0.enviadoEm > $1.enviadoEm }
    }

    public func entradas(doDia dia: String) -> [Entrada] {
        entradas().filter { Datas.diaBrasilia($0.enviadoEm) == dia }
    }

    public func pendentesNaFila() -> Int { lerFila().count }

    // MARK: rede

    public func atualizar(desde: String, ate: String) async throws {
        let recebidas = try await api.entradas(desde: desde, ate: ate)
        let mantidas = lerCache().filter { e in
            let d = Datas.diaBrasilia(e.enviadoEm)
            return !(d >= desde && d <= ate)
        }
        var cache = mantidas + recebidas
        let limite = agora().addingTimeInterval(-Double(Self.diasDeCache) * 86400)
        cache.removeAll { $0.enviadoEm < limite }
        salvarCache(cache)
    }

    public func marcar(id: String, situacao: Situacao, odd: Double?, stake: Double?) async -> ResultadoMarcacao {
        do {
            let e = try await api.marcar(id: id, situacao: situacao, odd: odd, stake: stake)
            upsert(e)
            removerDaFila(id)
            return .enviada(e)
        } catch ErroAPI.invalido(let msg) {
            return .recusada(msg)
        } catch ErroAPI.naoEncontrado {
            return .recusada("entrada não encontrada")
        } catch {
            var fila = lerFila().filter { $0.id != id }
            fila.append(MarcacaoPendente(id: id, situacao: situacao, odd: odd, stake: stake, criadaEm: agora()))
            salvarFila(fila)
            return .naFila
        }
    }

    public func enviarFila() async -> Int {
        var enviadas = 0
        for p in lerFila().sorted(by: { $0.criadaEm < $1.criadaEm }) {
            do {
                let e = try await api.marcar(id: p.id, situacao: p.situacao, odd: p.odd, stake: p.stake)
                upsert(e)
                removerDaFila(p.id, criadaEm: p.criadaEm)
                enviadas += 1
            } catch ErroAPI.invalido, ErroAPI.naoEncontrado {
                removerDaFila(p.id, criadaEm: p.criadaEm)
            } catch {
                break
            }
        }
        return enviadas
    }

    // MARK: persistência (arquivo ilegível = vazio)

    private func lerCache() -> [Entrada] {
        guard let d = try? armazenamento.ler(Self.arquivoCache),
              let v = try? JSONDecoder.ark.decode([Entrada].self, from: d) else { return [] }
        return v
    }

    private func salvarCache(_ v: [Entrada]) {
        if let d = try? JSONEncoder.ark.encode(v) { try? armazenamento.gravar(Self.arquivoCache, d) }
    }

    private func lerFila() -> [MarcacaoPendente] {
        guard let d = try? armazenamento.ler(Self.arquivoFila),
              let v = try? JSONDecoder.ark.decode([MarcacaoPendente].self, from: d) else { return [] }
        return v
    }

    private func salvarFila(_ v: [MarcacaoPendente]) {
        if let d = try? JSONEncoder.ark.encode(v) { try? armazenamento.gravar(Self.arquivoFila, d) }
    }

    private func upsert(_ e: Entrada) {
        var cache = lerCache()
        if let i = cache.firstIndex(where: { $0.id == e.id }) { cache[i] = e } else { cache.append(e) }
        salvarCache(cache)
    }

    /// Com `criadaEm`, só remove a pendência exata (uma remarcação feita durante o envio sobrevive).
    private func removerDaFila(_ id: String, criadaEm: Date? = nil) {
        let fila = lerFila()
        let nova = fila.filter { $0.id != id || (criadaEm != nil && $0.criadaEm != criadaEm) }
        if nova.count != fila.count { salvarFila(nova) }
    }
}
