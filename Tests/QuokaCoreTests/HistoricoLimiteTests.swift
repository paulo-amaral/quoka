import XCTest
@testable import QuokaCore

final class HistoricoLimiteTests: XCTestCase {
    func testLimiteDescartaOsMaisAntigos() {
        var h = Historico<Int>(limite: 2)
        h.registrar(1); h.registrar(2); h.registrar(3)
        XCTAssertEqual(h.desfazer(atual: 4), 3)
        XCTAssertEqual(h.desfazer(atual: 3), 2)
        XCTAssertNil(h.desfazer(atual: 2))
    }
}
