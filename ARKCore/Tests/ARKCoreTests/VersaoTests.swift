import XCTest
@testable import ARKCore

final class VersaoTests: XCTestCase {
    func test_versao() {
        XCTAssertEqual(ARKCoreVersao.texto, "1")
    }
}
