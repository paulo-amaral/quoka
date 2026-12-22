import XCTest
@testable import QuokaCore

final class HistoricoTests: XCTestCase {
    func testDesfazerEhRefazer() {
        var h = Historico<String>()
        h.registrar("original")
        XCTAssertEqual(h.desfazer(atual: "editado"), "original")
        XCTAssertEqual(h.refazer(atual: "original"), "editado")
        XCTAssertTrue(h.podeDesfazer)
        XCTAssertFalse(h.podeRefazer)
    }

    func testNovaMudancaLimpaRefazer() {
        var h = Historico<Int>()
        h.registrar(1)
        _ = h.desfazer(atual: 2)
        XCTAssertTrue(h.podeRefazer)
        h.registrar(3)
        XCTAssertFalse(h.podeRefazer)
    }

    func testDesfazerVazioNaoFazNada() {
        var h = Historico<Int>()
        XCTAssertNil(h.desfazer(atual: 1))
        XCTAssertNil(h.refazer(atual: 1))
        XCTAssertNil(h.topoDesfazer)
    }

    func testTiposDeOperacaoNaOrdemCerta() {
        var h = Historico<TipoOperacao>()
        h.registrar(.paginas)
        h.registrar(.anotacao)
        XCTAssertEqual(h.topoDesfazer, .anotacao)
        XCTAssertEqual(h.desfazer(atual: .anotacao), .anotacao)
        XCTAssertEqual(h.topoDesfazer, .paginas)
        XCTAssertEqual(h.topoRefazer, .anotacao)
    }

    func testLimpar() {
        var h = Historico<Int>()
        h.registrar(1)
        h.limpar()
        XCTAssertFalse(h.podeDesfazer)
    }
}
