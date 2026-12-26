import XCTest
@testable import ARKCore

final class FormatoTests: XCTestCase {
    func test_formatos() {
        XCTAssertEqual(Formato.odd(1.4), "1,40")
        XCTAssertEqual(Formato.odd(nil), "?")
        XCTAssertEqual(Formato.dinheiro(14.6), "+R$ 14,60")
        XCTAssertEqual(Formato.dinheiro(-10), "\u{2212}R$ 10,00")
        XCTAssertEqual(Formato.dinheiro(0), "R$ 0,00")
        XCTAssertEqual(Formato.percentual(0.4712), "47,1%")
        XCTAssertEqual(Formato.percentual(nil), "–")
        XCTAssertEqual(Formato.placar("1-0"), "1x0")
        XCTAssertEqual(Formato.placar(nil), "?")
        XCTAssertEqual(Formato.minuto(65), "65'")
        XCTAssertEqual(Formato.minuto(nil), "?")
    }

    func test_iniciais() {
        XCTAssertEqual(Formato.iniciais("Udinese"), "UDI")
        XCTAssertEqual(Formato.iniciais("Real Madrid"), "RMA")
        XCTAssertEqual(Formato.iniciais(nil), "?")
        XCTAssertEqual(Formato.iniciais(""), "?")
        XCTAssertEqual(Formato.iniciais("   "), "?")
        XCTAssertEqual(Formato.iniciais("AB"), "AB")
    }

    func test_ler_odd() {
        XCTAssertEqual(Formato.lerOdd("1,65"), 1.65)
        XCTAssertEqual(Formato.lerOdd("1.65"), 1.65)
        XCTAssertEqual(Formato.lerOdd(" 1,65 "), 1.65)
        XCTAssertNil(Formato.lerOdd("1"))
        XCTAssertNil(Formato.lerOdd(""))
        XCTAssertNil(Formato.lerOdd("abc"))
        XCTAssertNil(Formato.lerOdd("0,9"))
        XCTAssertNil(Formato.lerOdd("1001"))
        XCTAssertEqual(Formato.lerOdd("1000"), 1000)
    }

    func test_acerto_empate() {
        XCTAssertEqual(Formato.acertoEmpate(odd: 1.5), 0.6803, accuracy: 0.0001)
    }

    func test_info_alerta() {
        XCTAssertEqual(InfoAlerta.ordem, ["TRIPLEX", "OVER", "ZEBRA"])
        XCTAssertEqual(InfoAlerta.nome("OVER"), "Over Gols")
        XCTAssertEqual(InfoAlerta.nome("ZEBRA"), "Zebra expulsa")
        XCTAssertEqual(InfoAlerta.nome("TRIPLEX"), "TRIPLEX")
        XCTAssertEqual(InfoAlerta.nome("XYZ"), "XYZ")
        XCTAssertEqual(InfoAlerta.corHex("TRIPLEX"), "#3DF07A")
        XCTAssertEqual(InfoAlerta.corHex("OVER"), "#A9A6FF")
        XCTAssertEqual(InfoAlerta.corHex("ZEBRA"), "#FFB547")
        XCTAssertEqual(InfoAlerta.corHex("XYZ"), "#9BA3AF")
    }
}
