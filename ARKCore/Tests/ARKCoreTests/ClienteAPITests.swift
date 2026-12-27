import XCTest
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import ARKCore

final class TransporteFalso: Transporte, @unchecked Sendable {
    private let lock = NSLock()
    private var _pedidos: [URLRequest] = []
    var status: Int
    var corpo: Data
    var erro: Error?

    init(status: Int = 200, json: String = "{}", erro: Error? = nil) {
        self.status = status; self.corpo = Data(json.utf8); self.erro = erro
    }

    var ultimo: URLRequest { lock.lock(); defer { lock.unlock() }; return _pedidos.last! }

    private func registrar(_ r: URLRequest) { lock.lock(); _pedidos.append(r); lock.unlock() }

    func enviar(_ req: URLRequest) async throws -> (Data, HTTPURLResponse) {
        registrar(req)
        if let erro { throw erro }
        let r = HTTPURLResponse(url: req.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (corpo, r)
    }
}

final class ClienteAPITests: XCTestCase {
    let base = URL(string: "https://exemplo.test")!
    let token = "segredo-xyz-123"

    let entradaJSON = """
    {"id":"39166-2","alerta":"TRIPLEX","casa":null,"fora":null,"campeonato":null,"minuto":null,
     "gols_aviso":null,"placar_aviso":null,"enviado_em":"2026-12-26T18:04:12+00:00",
     "placar_final":null,"resultado":null,"situacao":"peguei","odd":1.65,"stake":10.0,
     "marcado_em":"2026-12-26T18:05:00+00:00","escudo_casa":null,"escudo_fora":null}
    """

    func cliente(_ t: TransporteFalso) -> ClienteAPI { ClienteAPI(base: base, token: token, transporte: t) }

    func corpoJSON(_ r: URLRequest) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(r.httpBody)) as? [String: Any])
    }

    func test_cancelamento_nao_vira_erro_de_rede() async {
        for erro in [CancellationError() as Error, URLError(.cancelled)] {
            let f = TransporteFalso(erro: erro)
            do { _ = try await cliente(f).saude(); XCTFail() }
            catch is CancellationError {}
            catch { XCTFail("esperava CancellationError, veio \(error)") }
        }
    }

    func test_cabecalho_token() async throws {
        let t = TransporteFalso(json: #"{"ok":true,"ultimo_alerta_em":null,"listener_batida":null,"listener_vivo":true,"ark_sessao_valida":false}"#)
        _ = try await cliente(t).saude()
        XCTAssertEqual(t.ultimo.value(forHTTPHeaderField: "Authorization"), "Bearer \(token)")
        XCTAssertEqual(t.ultimo.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertNil(t.ultimo.value(forHTTPHeaderField: "Content-Type"))

        for (status, json) in [(401, "{}"), (404, "{}"), (422, #"{"detail":"x"}"#), (500, "")] {
            let f = TransporteFalso(status: status, json: json)
            do { _ = try await cliente(f).saude(); XCTFail() } catch {
                XCTAssertFalse("\(error)".contains(token))
                XCTAssertFalse(String(describing: error).contains(token))
                XCTAssertFalse(error.localizedDescription.contains(token))
            }
        }
        let f = TransporteFalso(erro: URLError(.notConnectedToInternet))
        do { _ = try await cliente(f).saude(); XCTFail() } catch {
            XCTAssertFalse("\(error)".contains(token))
            guard case ErroAPI.rede = error else { return XCTFail("esperava .rede") }
        }
    }

    func test_entradas_query() async throws {
        let t = TransporteFalso(json: "[\(entradaJSON)]")
        let r = try await cliente(t).entradas(desde: "2026-12-26", ate: "2026-12-26")
        XCTAssertEqual(r.count, 1)
        let c = URLComponents(url: t.ultimo.url!, resolvingAgainstBaseURL: false)!
        XCTAssertEqual(c.path, "/entradas")
        XCTAssertEqual(t.ultimo.httpMethod, "GET")
        XCTAssertEqual(c.queryItems?.first { $0.name == "desde" }?.value, "2026-12-26")
        XCTAssertEqual(c.queryItems?.first { $0.name == "ate" }?.value, "2026-12-26")
    }

    func test_marcar_corpo() async throws {
        let t = TransporteFalso(json: entradaJSON)
        let e = try await cliente(t).marcar(id: "39166-2", situacao: .peguei, odd: 1.65, stake: nil)
        XCTAssertEqual(e.id, "39166-2")
        XCTAssertEqual(t.ultimo.httpMethod, "PUT")
        XCTAssertEqual(t.ultimo.url?.path, "/entradas/39166-2/marcacao")
        XCTAssertEqual(t.ultimo.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let o = try corpoJSON(t.ultimo)
        XCTAssertEqual(Set(o.keys), ["situacao", "odd"])
        XCTAssertEqual(o["situacao"] as? String, "peguei")
        XCTAssertEqual(o["odd"] as? Double, 1.65)
    }

    func test_id_codificado_no_caminho() async throws {
        let t = TransporteFalso(json: entradaJSON)
        _ = try await cliente(t).marcar(id: "a b/c", situacao: .semTempo, odd: nil, stake: nil)
        XCTAssertEqual(t.ultimo.url?.absoluteString, "https://exemplo.test/entradas/a%20b%2Fc/marcacao")
    }

    func test_resultado_null() async throws {
        let t = TransporteFalso(json: entradaJSON)
        _ = try await cliente(t).resultado(id: "39166-2", placarFinal: nil)
        XCTAssertEqual(t.ultimo.httpMethod, "PUT")
        XCTAssertEqual(t.ultimo.url?.path, "/entradas/39166-2/resultado")
        let o = try corpoJSON(t.ultimo)
        XCTAssertEqual(o.count, 1)
        XCTAssertTrue(o["placar_final"] is NSNull)
        _ = try await cliente(t).resultado(id: "1", placarFinal: "2-1")
        XCTAssertEqual(try corpoJSON(t.ultimo)["placar_final"] as? String, "2-1")
    }

    func test_erro_401() async {
        await assertErro(status: 401, json: #"{"detail":"não autorizado"}"#, esperado: .naoAutorizado)
    }
    func test_erro_404() async {
        await assertErro(status: 404, json: #"{"detail":"entrada não encontrada"}"#, esperado: .naoEncontrado)
    }
    func test_erro_422_string() async {
        await assertErro(status: 422, json: #"{"detail":"entrada sem gols do aviso: x"}"#,
                         esperado: .invalido("entrada sem gols do aviso: x"))
    }
    func test_erro_422_detail_vazio() async {
        await assertErro(status: 422, json: #"{"detail":""}"#, esperado: .invalido("valor inválido"))
        await assertErro(status: 422, json: #"{"detail":"  "}"#, esperado: .invalido("valor inválido"))
    }
    func test_erro_422_lista() async {
        await assertErro(status: 422, json: #"{"detail":[{"loc":["body","odd"],"msg":"m","type":"t"}]}"#,
                         esperado: .invalido("valor inválido"))
    }
    func test_erro_500() async {
        await assertErro(status: 500, json: "", esperado: .servidor(500))
        await assertErro(status: 405, json: #"{"detail":"Method Not Allowed"}"#, esperado: .servidor(405))
    }

    func assertErro(status: Int, json: String, esperado: ErroAPI, file: StaticString = #filePath, line: UInt = #line) async {
        let t = TransporteFalso(status: status, json: json)
        do { _ = try await cliente(t).config(); XCTFail("deveria falhar", file: file, line: line) }
        catch { XCTAssertEqual(error as? ErroAPI, esperado, file: file, line: line) }
    }

    func test_teste_push_enviado_false() async throws {
        let t = TransporteFalso(json: #"{"ok":true,"enviado":false}"#)
        let v = try await cliente(t).testePush()
        XCTAssertFalse(v)
        XCTAssertEqual(t.ultimo.httpMethod, "POST")
        XCTAssertEqual(t.ultimo.url?.path, "/teste-push")
        XCTAssertNil(t.ultimo.httpBody)
    }

    func test_salvar_config_omite_nil_e_nao_converte_chaves() async throws {
        let t = TransporteFalso(json: #"{"odd_min":{"OVER":1.8},"stake_padrao":25}"#)
        let c = try await cliente(t).salvarConfig(oddMin: ["OVER": 1.8, "MEU_COD": 2.0], stakePadrao: nil)
        XCTAssertEqual(c.stakePadrao, 25)
        XCTAssertEqual(t.ultimo.httpMethod, "PUT")
        XCTAssertEqual(t.ultimo.url?.path, "/config")
        let o = try corpoJSON(t.ultimo)
        XCTAssertEqual(Set(o.keys), ["odd_min"])
        XCTAssertEqual(Set((o["odd_min"] as! [String: Any]).keys), ["OVER", "MEU_COD"])
    }

    func test_metricas_query() async throws {
        let g = #"{"recebidas":0,"greens":0,"reds":0,"a_conferir":0,"sem_resultado":0,"acerto":null,"pegas":0,"pegas_greens":0,"acerto_pegas":null,"odd_media":null,"lucro":0,"roi":null,"nao_peguei":0,"sem_tempo":0,"pendentes":0}"#
        let t = TransporteFalso(json: #"{"total":\#(g),"por_alerta":{"TRIPLEX":\#(g)}}"#)
        let m = try await cliente(t).metricas(periodo: .mes, data: "2026-12-26")
        XCTAssertNotNil(m.porAlerta["TRIPLEX"])
        let c = URLComponents(url: t.ultimo.url!, resolvingAgainstBaseURL: false)!
        XCTAssertEqual(c.path, "/metricas")
        XCTAssertEqual(c.queryItems?.first { $0.name == "periodo" }?.value, "mes")
        XCTAssertEqual(c.queryItems?.first { $0.name == "data" }?.value, "2026-12-26")
    }

    func test_registrar_dispositivo_e_sessao() async throws {
        let t = TransporteFalso(json: #"{"ok":true}"#)
        try await cliente(t).registrarDispositivo(token: "ab12", tipo: "alerta")
        XCTAssertEqual(t.ultimo.httpMethod, "POST")
        XCTAssertEqual(t.ultimo.url?.path, "/dispositivos")
        var o = try corpoJSON(t.ultimo)
        XCTAssertEqual(o["token"] as? String, "ab12")
        XCTAssertEqual(o["tipo"] as? String, "alerta")
        try await cliente(t).enviarSessaoARK(cookie: "a=b")
        XCTAssertEqual(t.ultimo.url?.path, "/ark/sessao")
        o = try corpoJSON(t.ultimo)
        XCTAssertEqual(o["cookie"] as? String, "a=b")
    }

    func test_422_nao_vaza_cookie_na_lista() async {
        let t = TransporteFalso(status: 422, json: #"{"detail":[{"loc":["body","cookie"],"msg":"Value error, cookie com caractere inválido","type":"value_error"}]}"#)
        do { try await cliente(t).enviarSessaoARK(cookie: "segredo"); XCTFail() }
        catch { XCTAssertEqual(error as? ErroAPI, .invalido("valor inválido")) }
    }
}
