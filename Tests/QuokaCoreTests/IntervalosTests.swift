import XCTest
@testable import QuokaCore

final class IntervalosTests: XCTestCase {
    func testIntervaloMistoComoNoExemplo() throws {
        let grupos = try IntervaloPaginas.grupos("1-3, 5, 8-10", total: 10)
        XCTAssertEqual(grupos, [[0, 1, 2], [4], [7, 8, 9]])
    }

    func testPaginasSemRepeticaoEmOrdem() throws {
        XCTAssertEqual(try IntervaloPaginas.paginas("5, 1-3, 2", total: 5), [0, 1, 2, 4])
    }

    func testTracoLongoEAceitoComoIntervalo() throws {
        XCTAssertEqual(try IntervaloPaginas.paginas("2–4", total: 4), [1, 2, 3])
    }

    func testEntradaVaziaTemErroClaro() {
        XCTAssertThrowsError(try IntervaloPaginas.grupos("   ", total: 3)) {
            XCTAssertEqual($0 as? ErroIntervalo, .vazio)
        }
    }

    func testTextoInvalido() {
        XCTAssertThrowsError(try IntervaloPaginas.grupos("1-a", total: 3)) {
            XCTAssertEqual($0 as? ErroIntervalo, .invalido("1-a"))
        }
    }

    func testIntervaloInvertido() {
        XCTAssertThrowsError(try IntervaloPaginas.grupos("5-2", total: 9)) {
            XCTAssertEqual($0 as? ErroIntervalo, .invertido("5-2"))
        }
    }

    func testPaginaForaDoDocumento() {
        XCTAssertThrowsError(try IntervaloPaginas.grupos("1, 9", total: 4)) {
            XCTAssertEqual($0 as? ErroIntervalo, .foraDoDocumento(numero: 9, total: 4))
        }
        XCTAssertThrowsError(try IntervaloPaginas.grupos("0", total: 4)) {
            XCTAssertEqual($0 as? ErroIntervalo, .foraDoDocumento(numero: 0, total: 4))
        }
    }

    func testVirgulaSobrandoEhInvalido() {
        XCTAssertThrowsError(try IntervaloPaginas.grupos("1,,2", total: 3))
    }

    func testMensagemEmPortugues() {
        XCTAssertTrue(ErroIntervalo.foraDoDocumento(numero: 9, total: 4).mensagem.contains("não existe"))
    }

    func testACadaN() throws {
        XCTAssertEqual(try PlanoDivisao.aCadaN(total: 7, n: 3), [[0, 1, 2], [3, 4, 5], [6]])
        XCTAssertEqual(try PlanoDivisao.aCadaN(total: 0, n: 3), [])
    }

    func testACadaNInvalido() {
        XCTAssertThrowsError(try PlanoDivisao.aCadaN(total: 5, n: 0))
    }

    func testPorCapitulosComPrefacio() {
        XCTAssertEqual(PlanoDivisao.porCapitulos(inicios: [2, 5], total: 8), [[0, 1], [2, 3, 4], [5, 6, 7]])
    }

    func testPorCapitulosComPrimeiroNaPrimeiraPagina() {
        XCTAssertEqual(PlanoDivisao.porCapitulos(inicios: [0, 3, 3, 99], total: 5), [[0, 1, 2], [3, 4]])
    }

    func testPorCapitulosSemCapitulos() {
        XCTAssertEqual(PlanoDivisao.porCapitulos(inicios: [], total: 5), [])
    }

    func testBrancoExigeSemTextoEPoucaTinta() {
        XCTAssertTrue(DetectorBranco.ehEmBranco(caracteres: 0, proporcaoTinta: 0.0))
        XCTAssertFalse(DetectorBranco.ehEmBranco(caracteres: 1, proporcaoTinta: 0.0))
        XCTAssertFalse(DetectorBranco.ehEmBranco(caracteres: 0, proporcaoTinta: 0.05))
    }
}
