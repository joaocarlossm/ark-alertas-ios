import Foundation

public struct MarcacaoPendente: Codable, Equatable, Sendable {
    public var id: String
    public var situacao: Situacao
    public var odd: Double?
    public var stake: Double?
    public var criadaEm: Date
    /// Identidade única da pendência (criadaEm tem resolução de 1 s e não serve para isso).
    public var chave: UUID

    public init(id: String, situacao: Situacao, odd: Double?, stake: Double?, criadaEm: Date,
                chave: UUID = UUID()) {
        self.id = id; self.situacao = situacao; self.odd = odd; self.stake = stake; self.criadaEm = criadaEm; self.chave = chave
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
    private static let arquivoCorrompida = "fila.corrompida.json"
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
        // Só o que existia antes do await é superado por este envio (o actor é reentrante).
        let superadas = Set(lerFila().filter { $0.id == id }.map(\.chave))
        do {
            let e = try await api.marcar(id: id, situacao: situacao, odd: odd, stake: stake)
            upsert(e)
            removerDaFila(chaves: superadas)
            return .enviada(e)
        } catch ErroAPI.invalido(let msg) {
            return .recusada(msg)
        } catch ErroAPI.naoEncontrado {
            return .recusada("entrada não encontrada")
        } catch {
            var fila = lerFila().filter { $0.id != id }
            fila.append(MarcacaoPendente(id: id, situacao: situacao, odd: odd, stake: stake, criadaEm: agora()))
            guard salvarFila(fila) else { return .recusada("não foi possível guardar a marcação") }
            return .naFila
        }
    }

    public func enviarFila() async -> Int {
        var enviadas = 0
        for p in lerFila().sorted(by: { $0.criadaEm < $1.criadaEm }) {
            do {
                let e = try await api.marcar(id: p.id, situacao: p.situacao, odd: p.odd, stake: p.stake)
                upsert(e)
                removerDaFila(chaves: [p.chave])
                enviadas += 1
            } catch ErroAPI.invalido, ErroAPI.naoEncontrado {
                removerDaFila(chaves: [p.chave])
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

    /// Antes de sobrescrever uma fila ilegível, guarda os bytes em "fila.corrompida.json".
    @discardableResult
    private func salvarFila(_ v: [MarcacaoPendente]) -> Bool {
        if let bruto = try? armazenamento.ler(Self.arquivoFila),
           (try? JSONDecoder.ark.decode([MarcacaoPendente].self, from: bruto)) == nil {
            guard (try? armazenamento.gravar(Self.arquivoCorrompida, bruto)) != nil else { return false }
        }
        guard let d = try? JSONEncoder.ark.encode(v),
              (try? armazenamento.gravar(Self.arquivoFila, d)) != nil else { return false }
        return true
    }

    private func upsert(_ e: Entrada) {
        var cache = lerCache()
        if let i = cache.firstIndex(where: { $0.id == e.id }) { cache[i] = e } else { cache.append(e) }
        salvarCache(cache)
    }

    private func removerDaFila(chaves: Set<UUID>) {
        guard !chaves.isEmpty else { return }
        let fila = lerFila()
        let nova = fila.filter { !chaves.contains($0.chave) }
        if nova.count != fila.count { salvarFila(nova) }
    }
}
