import XCTest
@testable import ARKCore

final class NotificacoesTests: XCTestCase {
    func test_rota_notificacao() {
        XCTAssertEqual(RotaNotificacao.de(["entrada_id": "40985", "tipo": "alerta"]), .entrada("40985"))
        XCTAssertEqual(RotaNotificacao.de(["tipo": "ark_sessao"]), .reconectarARK)
        XCTAssertEqual(RotaNotificacao.de(["tipo": "leitor_parado"]), .saude)
        XCTAssertEqual(RotaNotificacao.de(["tipo": "teste"]), .nenhuma)
        XCTAssertEqual(RotaNotificacao.de([:]), .nenhuma)
        XCTAssertEqual(RotaNotificacao.de(["entrada_id": ""]), .nenhuma)
        XCTAssertEqual(RotaNotificacao.de(["entrada_id": 12]), .nenhuma)
    }

    func test_acoes() {
        XCTAssertEqual(AcaoNotificacao.peguei.situacao, .peguei)
        XCTAssertEqual(AcaoNotificacao.naoPeguei.situacao, .naoPeguei)
        XCTAssertEqual(AcaoNotificacao.semTempo.situacao, .semTempo)
        XCTAssertEqual(AcaoNotificacao.naoPeguei.titulo, "Não peguei")
        XCTAssertEqual(AcaoNotificacao.semTempo.titulo, "Não deu tempo")
        XCTAssertEqual(AcaoNotificacao.peguei.titulo, "Peguei")
        XCTAssertEqual(Push.categoria, "ENTRADA")
    }

    func test_cookie_ark() {
        XCTAssertEqual(CookieARK.montar([("a", "1"), ("b", "ç"), ("", "x"), ("c", "2")]), "a=1; c=2")
        XCTAssertNil(CookieARK.montar([]))
        XCTAssertNil(CookieARK.montar([("a;b", "1"), ("c=d", "2")]))
    }

    func test_hex() {
        XCTAssertEqual(Push.hex(Data([0xAB, 0x01])), "ab01")
    }
}
