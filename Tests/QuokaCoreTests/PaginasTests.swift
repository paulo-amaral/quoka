import XCTest
@testable import QuokaCore

final class PaginasTests: XCTestCase {
    func testMoverParaFrenteEMantemOrdemRelativa() {
        let r = Paginas.mover(["a", "b", "c", "d"], posicoes: [0, 2], para: 4)
        XCTAssertEqual(r, ["b", "d", "a", "c"])
    }

    func testMoverParaTras() {
        let r = Paginas.mover(["a", "b", "c", "d"], posicoes: [2, 3], para: 0)
        XCTAssertEqual(r, ["c", "d", "a", "b"])
    }

    func testMoverNoMeioDaSelecao() {
        // mover "b" para a lacuna 2 (antes de "c") não muda nada
        XCTAssertEqual(Paginas.mover(["a", "b", "c"], posicoes: [1], para: 2), ["a", "b", "c"])
        XCTAssertEqual(Paginas.mover(["a", "b", "c"], posicoes: [0], para: 2), ["b", "a", "c"])
    }

    func testMoverIgnoraPosicoesInvalidasESemSelecao() {
        XCTAssertEqual(Paginas.mover(["a", "b"], posicoes: [], para: 0), ["a", "b"])
        XCTAssertEqual(Paginas.mover(["a", "b"], posicoes: [9], para: 0), ["a", "b"])
    }

    func testApagarRemoveSelecionadas() {
        XCTAssertEqual(Paginas.apagar(["a", "b", "c"], posicoes: [0, 2]), ["b"])
    }

    func testApagarNuncaZeraODocumento() {
        XCTAssertEqual(Paginas.apagar(["a", "b"], posicoes: [0, 1]), ["a", "b"])
    }

    func testDuplicarColocaCopiaDepoisDoOriginal() {
        XCTAssertEqual(Paginas.duplicar(["a", "b", "c"], posicoes: [0, 2]), ["a", "a", "b", "c", "c"])
    }

    func testInserirNaLacuna() {
        XCTAssertEqual(Paginas.inserir(["a", "b"], novos: ["x"], na: 1), ["a", "x", "b"])
        XCTAssertEqual(Paginas.inserir(["a"], novos: ["x"], na: 99), ["a", "x"])
        XCTAssertEqual(Paginas.inserir(["a"], novos: ["x"], na: -5), ["x", "a"])
    }

    func testLacunasAntesEDepoisDaSelecao() {
        XCTAssertEqual(Paginas.lacunaAntes([2, 4]), 2)
        XCTAssertEqual(Paginas.lacunaDepois([2, 4]), 5)
        XCTAssertNil(Paginas.lacunaAntes([]))
    }
}

final class SelecaoPaginasTests: XCTestCase {
    func testCliquePlanoSubstitui() {
        var s = SelecaoPaginas()
        s.clicar(1)
        s.clicar(3)
        XCTAssertEqual(s.ordenadas, [3])
    }

    func testComandoAcrescentaEDesmarca() {
        var s = SelecaoPaginas()
        s.clicar(1)
        s.clicar(3, comando: true)
        XCTAssertEqual(s.ordenadas, [1, 3])
        s.clicar(1, comando: true)
        XCTAssertEqual(s.ordenadas, [3])
    }

    func testDeslocamentoSelecionaIntervaloAteAAncora() {
        var s = SelecaoPaginas()
        s.clicar(4)
        s.clicar(2, deslocamento: true)
        XCTAssertEqual(s.ordenadas, [2, 3, 4])
        s.clicar(0, deslocamento: true)
        XCTAssertEqual(s.ordenadas, [0, 1, 2, 3, 4])
    }

    func testDeslocamentoSemAncoraViraCliquePlano() {
        var s = SelecaoPaginas()
        s.clicar(3, deslocamento: true)
        XCTAssertEqual(s.ordenadas, [3])
    }

    func testAjustarTiraPosicoesForaDoTotal() {
        var s = SelecaoPaginas()
        s.selecionarTudo(total: 5)
        s.ajustar(total: 3)
        XCTAssertEqual(s.ordenadas, [0, 1, 2])
    }

    func testSelecionarTudoEmDocumentoVazio() {
        var s = SelecaoPaginas()
        s.selecionarTudo(total: 0)
        XCTAssertTrue(s.vazia)
    }
}
