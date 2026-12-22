import XCTest
@testable import QuokaCore

final class NavegacaoTests: XCTestCase {
    func testCursorComecaEmUm() {
        XCTAssertEqual(CursorBusca(total: 4).texto, "1 de 4")
        XCTAssertEqual(CursorBusca(total: 0).texto, "0 de 0")
    }

    func testCursorDaVoltaNoFimEInicio() {
        var c = CursorBusca(total: 3)
        c.proximo(); c.proximo()
        XCTAssertEqual(c.texto, "3 de 3")
        c.proximo()
        XCTAssertEqual(c.texto, "1 de 3")
        c.anterior()
        XCTAssertEqual(c.texto, "3 de 3")
    }

    func testCursorSemResultadosNaoQuebra() {
        var c = CursorBusca(total: 0)
        c.proximo(); c.anterior()
        XCTAssertEqual(c.indice, 0)
    }

    func testCampoPaginaLimitaAoIntervalo() {
        XCTAssertEqual(CampoPagina.indice(de: "1", total: 5), 0)
        XCTAssertEqual(CampoPagina.indice(de: " 3 ", total: 5), 2)
        XCTAssertEqual(CampoPagina.indice(de: "99", total: 5), 4)
        XCTAssertEqual(CampoPagina.indice(de: "0", total: 5), 0)
        XCTAssertNil(CampoPagina.indice(de: "abc", total: 5))
        XCTAssertNil(CampoPagina.indice(de: "2", total: 0))
    }

    func testZoomSobeEDesceNosDegraus() {
        XCTAssertEqual(DegrausZoom.ajustado(1, aumentar: true), 1.25)
        XCTAssertEqual(DegrausZoom.ajustado(1, aumentar: false), 0.75)
        XCTAssertEqual(DegrausZoom.ajustado(4, aumentar: true), 4)
        XCTAssertEqual(DegrausZoom.ajustado(0.25, aumentar: false), 0.25)
    }
}
