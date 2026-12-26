import XCTest
@testable import ARKCore

final class DatasTests: XCTestCase {
    func test_dia_brasilia_virada() {
        let antes = Datas.lerTimestamp("2026-12-27T02:50:00+00:00")!
        let depois = Datas.lerTimestamp("2026-12-27T03:10:00+00:00")!
        XCTAssertEqual(Datas.diaBrasilia(antes), "2026-12-26")
        XCTAssertEqual(Datas.diaBrasilia(depois), "2026-12-27")
        setenv("TZ", "Asia/Tokyo", 1)
        tzset()
        NSTimeZone.resetSystemTimeZone()
        XCTAssertEqual(Datas.diaBrasilia(antes), "2026-12-26")
        XCTAssertEqual(Datas.diaBrasilia(depois), "2026-12-27")
        unsetenv("TZ")
        tzset()
        NSTimeZone.resetSystemTimeZone()
    }

    func test_somar_dias() {
        XCTAssertEqual(Datas.somarDias("2026-12-26", 1), "2026-12-27")
        XCTAssertEqual(Datas.somarDias("2026-12-31", 1), "2027-01-01")
        XCTAssertEqual(Datas.somarDias("2026-03-01", -1), "2026-02-28")
        XCTAssertEqual(Datas.somarDias("2026-12-26", 0), "2026-12-26")
    }

    func test_fuso() {
        XCTAssertEqual(Datas.fusoBrasilia.identifier, "America/Sao_Paulo")
    }
}
