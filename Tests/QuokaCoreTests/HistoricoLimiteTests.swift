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

final class HistoricoManterTests: XCTestCase {
    func testManterFiltraAsDuasPilhas() {
        var h = Historico<TipoOperacao>()
        h.registrar(.anotacao); h.registrar(.paginas); h.registrar(.anotacao)
        _ = h.desfazer(atual: .anotacao)
        h.manter { $0 == .paginas }
        XCTAssertFalse(h.podeRefazer)
        XCTAssertEqual(h.topoDesfazer, .paginas)
        XCTAssertEqual(h.desfazer(atual: .paginas), .paginas)
        XCTAssertFalse(h.podeDesfazer)
    }
}
