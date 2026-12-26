import XCTest
@testable import ARKCore

final class ModelosTests: XCTestCase {
    func entrada(_ json: String) throws -> Entrada {
        try JSONDecoder.ark.decode(Entrada.self, from: Data(json.utf8))
    }

    func test_decodifica_entrada_completa() throws {
        let e = try entrada(Fixtures.entradaCompleta)
        XCTAssertEqual(e.id, "40985")
        XCTAssertEqual(e.situacao, .peguei)
        XCTAssertEqual(e.golsAviso, 0)
        XCTAssertEqual(e.enviadoEm, Date(timeIntervalSince1970: 1798308252))
        XCTAssertNotNil(e.marcadoEm)
        XCTAssertEqual(e.escudoCasa, URL(string: "https://exemplo.com/genoa.png"))
        XCTAssertNil(e.escudoFora)
    }

    func test_decodifica_entrada_incompleta() throws {
        let e = try entrada(Fixtures.entradaIncompleta)
        XCTAssertNil(e.casa)
        XCTAssertNil(e.minuto)
        XCTAssertEqual(Formato.placar(e.placarAviso), "?")
        XCTAssertEqual(Formato.iniciais(e.casa), "?")
        XCTAssertTrue(e.pendenteMarcacao)
    }

    func test_timestamp_com_fracao() {
        XCTAssertNotNil(Datas.lerTimestamp("2026-12-01T10:00:00.123456+00:00"))
        XCTAssertNotNil(Datas.lerTimestamp("2026-12-01T10:00:00+00:00"))
        XCTAssertNil(Datas.lerTimestamp("lixo"))
    }

    func test_timestamp_invalido_falha_decodificacao() {
        let json = Fixtures.entradaIncompleta.replacingOccurrences(of: "2026-12-26T18:04:12+00:00", with: "ontem")
        XCTAssertThrowsError(try entrada(json))
    }

    func test_estado_resultado() throws {
        let e = try entrada(Fixtures.entradaIncompleta)
        let h = 3600.0
        XCTAssertEqual(e.estadoResultado(agora: e.enviadoEm.addingTimeInterval(23 * h)), .aguardando)
        XCTAssertEqual(e.estadoResultado(agora: e.enviadoEm.addingTimeInterval(25 * h)), .aConferir)
        var g = e; g.resultado = .green
        XCTAssertEqual(g.estadoResultado(agora: e.enviadoEm.addingTimeInterval(99 * h)), .green)
        g.resultado = .red
        XCTAssertEqual(g.estadoResultado(agora: e.enviadoEm), .red)
    }

    func test_lucro() throws {
        var e = try entrada(Fixtures.entradaIncompleta)
        XCTAssertNil(e.lucro())
        e.situacao = .peguei; e.odd = 1.5; e.stake = 10; e.resultado = .green
        XCTAssertEqual(e.lucro()!, 4.7, accuracy: 0.001)
        e.resultado = .red
        XCTAssertEqual(e.lucro()!, -10, accuracy: 0.001)
        e.resultado = nil
        XCTAssertNil(e.lucro())
        e.resultado = .green; e.situacao = .naoPeguei
        XCTAssertNil(e.lucro())
    }

    func test_decodifica_metricas_e_config() throws {
        let m = try JSONDecoder.ark.decode(Metricas.self, from: Data(Fixtures.metricas.utf8))
        XCTAssertNotNil(m.porAlerta["OVER"])
        XCTAssertNil(m.porAlerta["OVER"]!.acerto)
        XCTAssertEqual(m.total.aConferir, 1)
        XCTAssertEqual(m.total.pegasGreens, 3)
        XCTAssertEqual(m.total.roi!, 0.4712, accuracy: 0.00001)
        let c = try JSONDecoder.ark.decode(ConfigARK.self, from: Data(Fixtures.config.utf8))
        XCTAssertEqual(c.oddMin["TRIPLEX"], 1.4)
        XCTAssertEqual(c.stakePadrao, 10.0)
    }

    func test_decodifica_saude() throws {
        let s = try JSONDecoder.ark.decode(Saude.self, from: Data(Fixtures.saude.utf8))
        XCTAssertTrue(s.ok)
        XCTAssertTrue(s.listenerVivo)
        XCTAssertFalse(s.arkSessaoValida)
        XCTAssertNotNil(s.listenerBatida)
    }

    func test_codifica_snake_case() throws {
        let e = try entrada(Fixtures.entradaCompleta)
        let data = try JSONEncoder.ark.encode(e)
        let texto = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(texto.contains("\"enviado_em\""))
        XCTAssertTrue(texto.contains("\"gols_aviso\""))
    }

    func test_ida_e_volta() throws {
        let e = try entrada(Fixtures.entradaCompleta.replacingOccurrences(of: ".123456", with: ""))
        let volta = try JSONDecoder.ark.decode(Entrada.self, from: JSONEncoder.ark.encode(e))
        XCTAssertEqual(e, volta)
    }
}

extension ModelosTests {
    func test_escudo_invalido_vira_nil() throws {
        for ruim in ["", "http://a b/%%%"] {
            let json = Fixtures.entradaCompleta.replacingOccurrences(
                of: "\"https://exemplo.com/genoa.png\"", with: "\"\(ruim)\"")
            let e = try entrada(json)
            XCTAssertNil(e.escudoCasa, ruim)
            XCTAssertEqual(e.id, "40985")
        }
    }
}
