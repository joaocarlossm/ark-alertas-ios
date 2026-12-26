import XCTest
@testable import ARKCore

class APIFalsa: APIARK, @unchecked Sendable {
    var erro: ErroAPI?
    var servidor: [Entrada] = []
    var marcadas: [String] = []

    func saude() async throws -> Saude { throw ErroAPI.rede("x") }
    func entradas(desde: String, ate: String) async throws -> [Entrada] {
        if let erro { throw erro }
        return servidor
    }
    func marcar(id: String, situacao: Situacao, odd: Double?, stake: Double?) async throws -> Entrada {
        if let erro { throw erro }
        marcadas.append(id)
        var e = servidor.first { $0.id == id } ?? Entrada(id: id, alerta: "TRIPLEX", enviadoEm: Date(timeIntervalSince1970: 1_798_000_000))
        e.situacao = situacao; e.odd = odd; e.stake = stake
        return e
    }
    func resultado(id: String, placarFinal: String?) async throws -> Entrada { throw ErroAPI.rede("x") }
    func metricas(periodo: Periodo, data: String) async throws -> Metricas { throw ErroAPI.rede("x") }
    func config() async throws -> ConfigARK { throw ErroAPI.rede("x") }
    func salvarConfig(oddMin: [String: Double]?, stakePadrao: Double?) async throws -> ConfigARK { throw ErroAPI.rede("x") }
    func registrarDispositivo(token: String, tipo: String) async throws {}
    func enviarSessaoARK(cookie: String) async throws {}
    func testePush() async throws -> Bool { true }
}

final class RepositorioTests: XCTestCase {
    let agora = Datas.lerTimestamp("2026-12-27T12:00:00Z")!

    func repo(_ api: APIFalsa, _ mem: MemoriaArmazenamento = MemoriaArmazenamento()) -> Repositorio {
        let a = agora
        return Repositorio(api: api, armazenamento: mem, agora: { a })
    }

    func entrada(_ id: String, _ quando: Date? = nil) -> Entrada {
        Entrada(id: id, alerta: "TRIPLEX", enviadoEm: quando ?? agora.addingTimeInterval(-3600))
    }

    func prepararCache(_ api: APIFalsa, _ r: Repositorio, _ es: [Entrada]) async throws {
        api.servidor = es
        try await r.atualizar(desde: "2026-12-01", ate: "2026-12-27")
    }

    func test_marcar_sem_rede_vai_para_fila_e_sai_depois() async throws {
        let api = APIFalsa(); let r = repo(api)
        try await prepararCache(api, r, [entrada("1")])
        api.erro = .rede("off")
        let res = await r.marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10)
        XCTAssertEqual(res, .naFila)
        let e = await r.entradas()
        XCTAssertEqual(e.first?.situacao, .peguei)
        XCTAssertEqual(e.first?.odd, 1.5)
        api.erro = nil
        let n = await r.enviarFila()
        XCTAssertEqual(n, 1)
        let p = await r.pendentesNaFila()
        XCTAssertEqual(p, 0)
        let e2 = await r.entradas()
        XCTAssertEqual(e2.first?.situacao, .peguei)
    }

    func test_marcar_sucesso_atualiza_cache() async {
        let api = APIFalsa(); let r = repo(api)
        let res = await r.marcar(id: "9", situacao: .semTempo, odd: nil, stake: nil)
        guard case .enviada(let e) = res else { return XCTFail("\(res)") }
        XCTAssertEqual(e.situacao, .semTempo)
        let todas = await r.entradas()
        XCTAssertEqual(todas.map(\.id), ["9"])
    }

    func test_fila_sobrevive_a_reabrir() async {
        let api = APIFalsa(); let mem = MemoriaArmazenamento()
        api.erro = .rede("off")
        _ = await repo(api, mem).marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10)
        let p = await repo(api, mem).pendentesNaFila()
        XCTAssertEqual(p, 1)
    }

    func test_marcar_recusado_nao_enfileira() async {
        let api = APIFalsa(); let r = repo(api)
        api.erro = .invalido("x")
        let res = await r.marcar(id: "1", situacao: .peguei, odd: 0.5, stake: 10)
        XCTAssertEqual(res, .recusada("x"))
        api.erro = .naoEncontrado
        let res2 = await r.marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10)
        XCTAssertEqual(res2, .recusada("entrada não encontrada"))
        let p = await r.pendentesNaFila()
        XCTAssertEqual(p, 0)
    }

    func test_nao_autorizado_enfileira() async {
        let api = APIFalsa(); let r = repo(api)
        api.erro = .naoAutorizado
        let res = await r.marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10)
        XCTAssertEqual(res, .naFila)
    }

    func test_remarcar_substitui_pendencia() async {
        let api = APIFalsa(); let r = repo(api)
        api.erro = .servidor(500)
        _ = await r.marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10)
        _ = await r.marcar(id: "1", situacao: .naoPeguei, odd: nil, stake: nil)
        let p = await r.pendentesNaFila()
        XCTAssertEqual(p, 1)
        api.erro = nil
        _ = await r.enviarFila()
        let todas = await r.entradas()
        XCTAssertEqual(todas.first?.situacao, .naoPeguei)
    }

    func test_enviarFila_para_no_erro_de_rede_e_descarta_recusadas() async {
        let api = APIFalsa(); let r = repo(api)
        api.erro = .rede("off")
        _ = await r.marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10)
        _ = await r.marcar(id: "2", situacao: .peguei, odd: 1.5, stake: 10)
        let n = await r.enviarFila()
        XCTAssertEqual(n, 0)
        var p = await r.pendentesNaFila()
        XCTAssertEqual(p, 2)
        api.erro = .invalido("ruim")
        let n2 = await r.enviarFila()
        XCTAssertEqual(n2, 0)
        p = await r.pendentesNaFila()
        XCTAssertEqual(p, 0)
    }

    func test_atualizar_descarta_antigas() async throws {
        let api = APIFalsa(); let r = repo(api)
        let velha = entrada("velha", agora.addingTimeInterval(-61 * 86400))
        try await prepararCache(api, r, [velha, entrada("nova")])
        let e = await r.entradas()
        XCTAssertEqual(e.map(\.id), ["nova"])
    }

    func test_atualizar_substitui_janela_e_mantem_resto() async throws {
        let api = APIFalsa(); let r = repo(api)
        let antiga = entrada("antiga", agora.addingTimeInterval(-5 * 86400))
        try await prepararCache(api, r, [antiga, entrada("a"), entrada("b")])
        api.servidor = [entrada("c")]
        try await r.atualizar(desde: "2026-12-27", ate: "2026-12-27")
        let ids = await r.entradas().map(\.id)
        XCTAssertEqual(Set(ids), ["antiga", "c"])
    }

    func test_entradas_do_dia_brasilia() async throws {
        let api = APIFalsa(); let r = repo(api)
        let tarde = Datas.lerTimestamp("2026-12-27T02:50:00Z")!
        try await prepararCache(api, r, [entrada("t", tarde)])
        let dia = await r.entradas(doDia: "2026-12-26")
        XCTAssertEqual(dia.map(\.id), ["t"])
        let outro = await r.entradas(doDia: "2026-12-27")
        XCTAssertTrue(outro.isEmpty)
    }

    func test_arquivo_corrompido_vira_vazio() async {
        let mem = MemoriaArmazenamento()
        try? mem.gravar("entradas.json", Data("lixo".utf8))
        try? mem.gravar("fila.json", Data("lixo".utf8))
        let r = repo(APIFalsa(), mem)
        let e = await r.entradas(); let p = await r.pendentesNaFila()
        XCTAssertTrue(e.isEmpty); XCTAssertEqual(p, 0)
    }

    func test_arquivo_armazenamento_cria_diretorio() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ark-\(UUID().uuidString)/sub")
        let a = ArquivoArmazenamento(diretorio: dir)
        XCTAssertNil(try a.ler("x.json"))
        try a.gravar("x.json", Data("oi".utf8))
        XCTAssertEqual(try a.ler("x.json"), Data("oi".utf8))
    }

    func test_remarcar_durante_envio_nao_perde() async throws {
        let api = PortaoAPI(); let r = repo(api)
        let a = Task { await r.marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10) }
        await api.esperarChamada()          // A está suspensa dentro da API
        api.proximoErro = .rede("off")
        let b = await r.marcar(id: "1", situacao: .naoPeguei, odd: nil, stake: nil)
        XCTAssertEqual(b, .naFila)
        api.liberar()
        _ = await a.value
        let p = await r.pendentesNaFila()
        XCTAssertEqual(p, 1)
        let e = await r.entradas()
        XCTAssertEqual(e.first?.situacao, .naoPeguei)
    }

    func test_mesmo_segundo_nao_remove_nova() async throws {
        let mem = MemoriaArmazenamento()
        let t = Date(timeIntervalSince1970: 1_798_000_000)
        let p1 = MarcacaoPendente(id: "1", situacao: .peguei, odd: 1.5, stake: 10, criadaEm: t)
        let p2 = MarcacaoPendente(id: "1", situacao: .naoPeguei, odd: nil, stake: nil, criadaEm: t)
        try mem.gravar("fila.json", try JSONEncoder.ark.encode([p1, p2]))
        let r = Repositorio(api: FalhaNaSegunda(), armazenamento: mem, agora: { t })
        let n = await r.enviarFila()
        XCTAssertEqual(n, 1)
        let restante = try JSONDecoder.ark.decode([MarcacaoPendente].self, from: try XCTUnwrap(mem.ler("fila.json")))
        XCTAssertEqual(restante.map(\.chave), [p2.chave])
    }

    func test_falha_ao_gravar_fila_recusa() async {
        let api = APIFalsa(); api.erro = .rede("off")
        let a = agora
        let r = Repositorio(api: api, armazenamento: GravacaoQuebrada(), agora: { a })
        let res = await r.marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10)
        XCTAssertEqual(res, .recusada("não foi possível guardar a marcação"))
    }

    func test_fila_ilegivel_faz_backup() async throws {
        let mem = MemoriaArmazenamento(); let lixo = Data("lixo".utf8)
        try mem.gravar("fila.json", lixo)
        let api = APIFalsa(); api.erro = .rede("off")
        let r = repo(api, mem)
        let res = await r.marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10)
        XCTAssertEqual(res, .naFila)
        XCTAssertEqual(try mem.ler("fila.corrompida.json"), lixo)
        let p = await r.pendentesNaFila()
        XCTAssertEqual(p, 1)
    }

    func test_fila_ausente_nao_gera_backup() async throws {
        let mem = MemoriaArmazenamento()
        let api = APIFalsa(); api.erro = .rede("off")
        _ = await repo(api, mem).marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10)
        XCTAssertNil(try mem.ler("fila.corrompida.json"))
    }
}

struct GravacaoQuebrada: Armazenamento {
    func ler(_ nome: String) throws -> Data? { nil }
    func gravar(_ nome: String, _ dados: Data) throws { throw CocoaError(.fileWriteUnknown) }
}

/// Primeira chamada de marcar passa; as seguintes falham por rede.
final class FalhaNaSegunda: APIFalsa, @unchecked Sendable {
    var chamadas = 0
    override func marcar(id: String, situacao: Situacao, odd: Double?, stake: Double?) async throws -> Entrada {
        chamadas += 1
        if chamadas > 1 { throw ErroAPI.rede("off") }
        return try await super.marcar(id: id, situacao: situacao, odd: odd, stake: stake)
    }
}

/// A primeira chamada de marcar suspende até `liberar()`; as seguintes usam `proximoErro`.
final class PortaoAPI: APIFalsa, @unchecked Sendable {
    var proximoErro: ErroAPI?
    private let trava = NSLock()
    private var primeira = true, jaChamou = false, jaSoltou = false
    private var soltar: CheckedContinuation<Void, Never>?

    func esperarChamada() async {
        while !(trava.withLock { jaChamou }) { await Task.yield() }
    }
    func liberar() {
        let c: CheckedContinuation<Void, Never>? = trava.withLock { jaSoltou = true; defer { soltar = nil }; return soltar }
        c?.resume()
    }

    override func marcar(id: String, situacao: Situacao, odd: Double?, stake: Double?) async throws -> Entrada {
        let ehPrimeira: Bool = trava.withLock { defer { primeira = false }; return primeira }
        if ehPrimeira {
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                let imediato: Bool = trava.withLock {
                    jaChamou = true
                    if jaSoltou { return true }
                    soltar = c; return false
                }
                if imediato { c.resume() }
            }
            return try await super.marcar(id: id, situacao: situacao, odd: odd, stake: stake)
        }
        if let proximoErro { throw proximoErro }
        return try await super.marcar(id: id, situacao: situacao, odd: odd, stake: stake)
    }
}
