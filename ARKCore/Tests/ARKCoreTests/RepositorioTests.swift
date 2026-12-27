import XCTest
@testable import ARKCore

class APIFalsa: APIARK, @unchecked Sendable {
    var erro: ErroAPI?
    var servidor: [Entrada] = []
    var marcadas: [String] = []
    var situacoesMarcadas: [Situacao] = []
    var aoBuscar: (@Sendable () async -> Void)?
    var aoMarcar: (@Sendable () -> Void)?

    func saude() async throws -> Saude { throw ErroAPI.rede("x") }
    func entradas(desde: String, ate: String) async throws -> [Entrada] {
        if let erro { throw erro }
        let lista = servidor
        await aoBuscar?()
        return lista
    }
    func marcar(id: String, situacao: Situacao, odd: Double?, stake: Double?) async throws -> Entrada {
        aoMarcar?()
        if let erro { throw erro }
        marcadas.append(id)
        situacoesMarcadas.append(situacao)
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
        // Mesmo id no mesmo segundo: vale a que entrou depois (p2); a p1 é superada e não é enviada.
        XCTAssertEqual(n, 1)
        let restante = try JSONDecoder.ark.decode([MarcacaoPendente].self, from: try XCTUnwrap(mem.ler("fila.json")))
        XCTAssertEqual(restante, [])
    }

    // MARK: marcarPrimeiroNaFila (ação da tela bloqueada)

    func filaDe(_ mem: MemoriaArmazenamento, _ nome: String = "fila.json") throws -> [MarcacaoPendente] {
        guard let d = try mem.ler(nome) else { return [] }
        return try JSONDecoder.ark.decode([MarcacaoPendente].self, from: d)
    }

    func test_primeiroNaFila_grava_na_fila_antes_da_api() async throws {
        let mem = MemoriaArmazenamento()
        let api = APIFalsa()
        nonisolated(unsafe) var vistaNaFila: [String] = []
        api.aoMarcar = { vistaNaFila = ((try? self.filaDe(mem)) ?? []).map(\.id) }
        let r = repo(api, mem)
        _ = await r.marcarPrimeiroNaFila(id: "7", situacao: .peguei, odd: 1.5, stake: 10)
        XCTAssertEqual(vistaNaFila, ["7"])
    }

    func test_primeiroNaFila_sucesso_esvazia_fila_e_atualiza_cache() async throws {
        let mem = MemoriaArmazenamento()
        let api = APIFalsa()
        let r = repo(api, mem)
        let res = await r.marcarPrimeiroNaFila(id: "7", situacao: .peguei, odd: 1.5, stake: 10)
        guard case .enviada(let e) = res else { return XCTFail("esperava .enviada: \(res)") }
        XCTAssertEqual(e.id, "7")
        XCTAssertEqual(try filaDe(mem), [])
        let lista = await r.entradas()
        XCTAssertEqual(lista.first?.situacao, .peguei)
    }

    func test_primeiroNaFila_erro_de_rede_mantem_na_fila() async throws {
        let mem = MemoriaArmazenamento()
        let api = APIFalsa(); api.erro = .rede("off")
        let res = await repo(api, mem).marcarPrimeiroNaFila(id: "7", situacao: .peguei, odd: nil, stake: nil)
        XCTAssertEqual(res, .naFila)
        XCTAssertEqual(try filaDe(mem).map(\.id), ["7"])
    }

    func test_primeiroNaFila_422_vai_para_recusadas() async throws {
        let mem = MemoriaArmazenamento()
        let api = APIFalsa(); api.erro = .invalido("odd inválida")
        let res = await repo(api, mem).marcarPrimeiroNaFila(id: "7", situacao: .peguei, odd: nil, stake: nil)
        XCTAssertEqual(res, .recusada("odd inválida"))
        XCTAssertEqual(try filaDe(mem), [])
        let rec = try JSONDecoder.ark.decode([MarcacaoRecusada].self, from: try XCTUnwrap(mem.ler("fila.recusadas.json")))
        XCTAssertEqual(rec.map(\.marcacao.id), ["7"])
        XCTAssertEqual(rec.first?.erro, "odd inválida")
    }

    func test_primeiroNaFila_falha_de_gravacao_recusa_sem_chamar_api() async {
        let api = APIFalsa()
        nonisolated(unsafe) var chamou = false
        api.aoMarcar = { chamou = true }
        let a = agora
        let r = Repositorio(api: api, armazenamento: GravacaoQuebrada(), agora: { a })
        let res = await r.marcarPrimeiroNaFila(id: "7", situacao: .peguei, odd: nil, stake: nil)
        XCTAssertEqual(res, .recusada("não foi possível guardar a marcação"))
        XCTAssertFalse(chamou)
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

    // MARK: recusadas, geração e fila por id

    func test_fila_recusada_vai_para_recusadas_com_mensagem() async {
        let api = APIFalsa(); let r = repo(api)
        api.erro = .rede("off")
        _ = await r.marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10)
        api.erro = .invalido("odd baixa")
        let n = await r.enviarFila()
        XCTAssertEqual(n, 0)
        let fila = await r.pendentesNaFila()
        let rec = await r.recusadas()
        let cont = await r.contarRecusadas()
        XCTAssertEqual(fila, 0)
        XCTAssertEqual(cont, 1)
        XCTAssertEqual(rec.first?.erro, "odd baixa")
        XCTAssertEqual(rec.first?.marcacao.id, "1")
        XCTAssertEqual(rec.first?.marcacao.odd, 1.5)
    }

    func test_fila_nao_encontrada_e_recusadas_acumulam_e_limpam() async {
        let api = APIFalsa(); let r = repo(api)
        api.erro = .rede("off")
        _ = await r.marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10)
        _ = await r.marcar(id: "2", situacao: .naoPeguei, odd: nil, stake: nil)
        api.erro = .naoEncontrado
        _ = await r.enviarFila()
        let rec = await r.recusadas()
        XCTAssertEqual(Set(rec.map(\.marcacao.id)), ["1", "2"])
        XCTAssertEqual(Set(rec.map(\.erro)), ["entrada não encontrada"])
        await r.limparRecusadas()
        let c = await r.contarRecusadas()
        XCTAssertEqual(c, 0)
    }

    func test_erro_de_rede_mantem_na_fila_e_nao_recusa() async {
        let api = APIFalsa(); let r = repo(api)
        api.erro = .rede("off")
        _ = await r.marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10)
        _ = await r.enviarFila()
        let fila = await r.pendentesNaFila()
        let cont = await r.contarRecusadas()
        XCTAssertEqual(fila, 1)
        XCTAssertEqual(cont, 0)
    }

    func test_atualizar_nao_sobrescreve_upsert_mais_novo() async throws {
        let api = APIFalsa(); let r = repo(api)
        try await prepararCache(api, r, [entrada("1")])
        let velha = entrada("1")   // o servidor ainda devolve sem marcação
        api.servidor = [velha]
        api.aoBuscar = { [r] in
            _ = await r.marcar(id: "1", situacao: .peguei, odd: 1.8, stake: 10)
        }
        try await r.atualizar(desde: "2026-12-01", ate: "2026-12-27")
        let e = await r.entradas()
        XCTAssertEqual(e.count, 1)
        XCTAssertEqual(e.first?.situacao, .peguei)
        XCTAssertEqual(e.first?.odd, 1.8)
    }

    func test_atualizar_mantem_entrada_nova_ausente_da_resposta() async throws {
        let api = APIFalsa(); let r = repo(api)
        api.servidor = []
        api.aoBuscar = { [r] in
            _ = await r.marcar(id: "9", situacao: .semTempo, odd: nil, stake: nil)
        }
        try await r.atualizar(desde: "2026-12-01", ate: "2026-12-27")
        let e = await r.entradas()
        XCTAssertEqual(e.map(\.id), ["9"])
    }

    func test_atualizar_ainda_substitui_o_que_nao_mudou_durante_a_busca() async throws {
        let api = APIFalsa(); let r = repo(api)
        _ = await r.marcar(id: "1", situacao: .peguei, odd: 1.5, stake: 10)
        var nova = entrada("1"); nova.resultado = .green
        api.servidor = [nova]
        try await r.atualizar(desde: "2026-12-01", ate: "2026-12-27")
        let e = await r.entradas()
        XCTAssertEqual(e.first?.resultado, .green)
    }

    func test_enviarFila_envia_so_a_mais_nova_por_id() async throws {
        let api = APIFalsa(); let mem = MemoriaArmazenamento(); let r = repo(api, mem)
        let velha = MarcacaoPendente(id: "1", situacao: .naoPeguei, odd: nil, stake: nil,
                                     criadaEm: agora.addingTimeInterval(-100))
        let nova = MarcacaoPendente(id: "1", situacao: .peguei, odd: 1.7, stake: 10, criadaEm: agora)
        let outra = MarcacaoPendente(id: "2", situacao: .semTempo, odd: nil, stake: nil,
                                     criadaEm: agora.addingTimeInterval(-50))
        try mem.gravar("fila.json", try JSONEncoder.ark.encode([nova, velha, outra]))
        let n = await r.enviarFila()
        XCTAssertEqual(n, 2)
        XCTAssertEqual(api.marcadas.sorted(), ["1", "2"])
        XCTAssertEqual(api.situacoesMarcadas.filter { $0 == .naoPeguei }.count, 0)
        let fila = await r.pendentesNaFila()
        XCTAssertEqual(fila, 0)
    }

    func test_enviarFila_remove_superada_mesmo_se_o_envio_falha() async throws {
        let api = APIFalsa(); let mem = MemoriaArmazenamento(); let r = repo(api, mem)
        let velha = MarcacaoPendente(id: "1", situacao: .naoPeguei, odd: nil, stake: nil,
                                     criadaEm: agora.addingTimeInterval(-100))
        let nova = MarcacaoPendente(id: "1", situacao: .peguei, odd: 1.7, stake: 10, criadaEm: agora)
        try mem.gravar("fila.json", try JSONEncoder.ark.encode([velha, nova]))
        api.erro = .rede("off")
        _ = await r.enviarFila()
        let fila = await r.pendentesNaFila()
        XCTAssertEqual(fila, 1)
        let e = await r.entradas()
        XCTAssertTrue(e.isEmpty) // cache vazio; só conferindo que nada quebrou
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
