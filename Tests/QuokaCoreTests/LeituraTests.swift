import XCTest
@testable import QuokaCore

final class LeituraTests: XCTestCase {
    func testAbrirColocaNoTopo() {
        var l = Leitura()
        l.abriu("/a.pdf")
        l.abriu("/b.pdf")
        XCTAssertEqual(l.caminhosRecentes, ["/b.pdf", "/a.pdf"])
    }

    func testReabrirNaoDuplicaEPreservaUltimaPagina() {
        var l = Leitura()
        l.abriu("/a.pdf")
        l.guardouPagina(7, de: "/a.pdf")
        l.abriu("/b.pdf")
        l.abriu("/a.pdf")
        XCTAssertEqual(l.caminhosRecentes, ["/a.pdf", "/b.pdf"])
        XCTAssertEqual(l.ultimaPagina(de: "/a.pdf"), 7)
    }

    func testLimiteDescartaOsMaisAntigos() {
        var l = Leitura(limite: 2)
        l.abriu("/1.pdf")
        l.abriu("/2.pdf")
        l.abriu("/3.pdf")
        XCTAssertEqual(l.caminhosRecentes, ["/3.pdf", "/2.pdf"])
    }

    func testPaginaNegativaEIgnorada() {
        var l = Leitura()
        l.guardouPagina(-1, de: "/a.pdf")
        XCTAssertTrue(l.itens.isEmpty)
    }

    func testGuardaPaginaDeArquivoNaoAbertoAntes() {
        var l = Leitura()
        l.guardouPagina(3, de: "/novo.pdf")
        XCTAssertEqual(l.ultimaPagina(de: "/novo.pdf"), 3)
        XCTAssertEqual(l.caminhosRecentes, ["/novo.pdf"])
    }

    func testDesconhecidoComecaNaPrimeira() {
        XCTAssertEqual(Leitura().ultimaPagina(de: "/x.pdf"), 0)
    }

    func testLimpar() {
        var l = Leitura()
        l.abriu("/a.pdf")
        l.limpar()
        XCTAssertTrue(l.itens.isEmpty)
    }

    func testIdaEVoltaCodificacao() throws {
        var l = Leitura()
        l.abriu("/a.pdf")
        l.guardouPagina(4, de: "/a.pdf")
        let dados = try JSONEncoder().encode(l)
        let volta = try JSONDecoder().decode(Leitura.self, from: dados)
        XCTAssertEqual(volta, l)
    }
}

final class LeituraRemoverTests: XCTestCase {
    func testRemoverTiraSoOArquivo() {
        var l = Leitura()
        l.abriu("/a.pdf"); l.abriu("/b.pdf")
        l.remover("/a.pdf")
        XCTAssertEqual(l.caminhosRecentes, ["/b.pdf"])
    }
}
