import XCTest
@testable import QuokaCore

final class AnotacoesTests: XCTestCase {
    private func destaque(pagina: Int, y: Double = 0.5, x: Double = 0.1) -> Anotacao {
        Anotacao(tipo: .destaque, pagina: pagina, retangulo: Retangulo(x: x, y: y, largura: 0.2, altura: 0.05))
    }

    func testRetanguloLimitaEntreZeroEUm() {
        let r = Retangulo(x: -1, y: 2, largura: 0.5, altura: 0.5)
        XCTAssertEqual(r.x, 0)
        XCTAssertEqual(r.y, 1)
    }

    func testNormalizacaoUsaTamanhoDaPagina() {
        let r = Retangulo.normalizado(x: 306, y: 396, largura: 102, altura: 79.2,
                                      paginaLargura: 612, paginaAltura: 792)
        XCTAssertEqual(r?.x ?? -1, 0.5, accuracy: 0.0001)
        XCTAssertEqual(r?.altura ?? -1, 0.1, accuracy: 0.0001)
        XCTAssertNil(Retangulo.normalizado(x: 0, y: 0, largura: 1, altura: 1, paginaLargura: 0, paginaAltura: 10))
    }

    func testPaginaNegativaViraZero() {
        XCTAssertEqual(destaque(pagina: -3).pagina, 0)
    }

    func testOrdenadasPorPaginaDepoisDeCimaParaBaixo() {
        var a = Anotacoes()
        let baixo = destaque(pagina: 0, y: 0.2)
        let cima = destaque(pagina: 0, y: 0.8)
        let outra = destaque(pagina: 2, y: 0.9)
        a.adicionar(outra); a.adicionar(baixo); a.adicionar(cima)
        XCTAssertEqual(a.ordenadas.map(\.id), [cima.id, baixo.id, outra.id])
        XCTAssertEqual(a.anotacoes(naPagina: 2).map(\.id), [outra.id])
    }

    func testEditarTextoDaNotaComDesfazerERefazer() {
        var lista = Anotacoes()
        let nota = Anotacao(tipo: .nota, pagina: 0, texto: "Ligar", retangulo: Retangulo(x: 0.1, y: 0.9, largura: 0.04, altura: 0.03))
        lista.adicionar(nota)
        lista.marcarSalvo()

        let efeito = lista.editarTexto(id: nota.id, texto: "Ligar amanhã")
        XCTAssertEqual(efeito, .editado(antes: nota, depois: lista.todas[0]))
        XCTAssertEqual(lista.todas.map(\.texto), ["Ligar amanhã"])
        XCTAssertEqual(lista.todas[0].id, nota.id)
        XCTAssertTrue(lista.naoSalvo)

        let editada = lista.todas[0]
        XCTAssertEqual(lista.desfazer(), .editado(antes: editada, depois: nota))
        XCTAssertEqual(lista.todas.map(\.texto), ["Ligar"])
        lista.refazer()
        XCTAssertEqual(lista.todas.map(\.texto), ["Ligar amanhã"])
    }

    func testEditarSemMudarOTextoNaoEntraNoHistorico() {
        var lista = Anotacoes()
        let nota = Anotacao(tipo: .nota, pagina: 0, texto: "Ligar", retangulo: Retangulo(x: 0.1, y: 0.9, largura: 0.04, altura: 0.03))
        lista.adicionar(nota)
        XCTAssertNil(lista.editarTexto(id: nota.id, texto: "Ligar"))
        XCTAssertNil(lista.editarTexto(id: UUID(), texto: "x"))
        lista.desfazer()
        XCTAssertTrue(lista.todas.isEmpty)
    }

    func testRemoverPeloId() {
        var a = Anotacoes()
        let x = destaque(pagina: 0)
        a.adicionar(x)
        XCTAssertEqual(a.remover(id: x.id)?.id, x.id)
        XCTAssertTrue(a.todas.isEmpty)
        XCTAssertNil(a.remover(id: x.id))
    }

    func testDesfazerAdicaoRemoveEDevolveEfeito() {
        var a = Anotacoes()
        let x = destaque(pagina: 0)
        a.adicionar(x)
        XCTAssertEqual(a.desfazer(), .removido(x))
        XCTAssertTrue(a.todas.isEmpty)
        XCTAssertTrue(a.podeRefazer)
    }

    func testRefazerRestauraEDesfazerRemocaoDevolveAdicao() {
        var a = Anotacoes()
        let x = destaque(pagina: 0)
        a.adicionar(x)
        a.desfazer()
        XCTAssertEqual(a.refazer(), .adicionado(x))
        XCTAssertEqual(a.todas.map(\.id), [x.id])
        a.remover(id: x.id)
        XCTAssertEqual(a.desfazer(), .adicionado(x))
        XCTAssertEqual(a.todas.map(\.id), [x.id])
    }

    func testNovaOperacaoLimpaRefazer() {
        var a = Anotacoes()
        a.adicionar(destaque(pagina: 0))
        a.desfazer()
        a.adicionar(destaque(pagina: 1))
        XCTAssertFalse(a.podeRefazer)
        XCTAssertNil(a.refazer())
    }

    func testDesfazerSemHistoricoNaoFazNada() {
        var a = Anotacoes()
        XCTAssertNil(a.desfazer())
        XCTAssertFalse(a.podeDesfazer)
    }

    func testCarregarNaoMarcaComoNaoSalvo() {
        var a = Anotacoes()
        a.carregar([destaque(pagina: 0)])
        XCTAssertEqual(a.todas.count, 1)
        XCTAssertFalse(a.naoSalvo)
        XCTAssertFalse(a.podeDesfazer)
    }

    func testNaoSalvoAteMarcarSalvo() {
        var a = Anotacoes()
        a.adicionar(destaque(pagina: 0))
        XCTAssertTrue(a.naoSalvo)
        a.marcarSalvo()
        XCTAssertFalse(a.naoSalvo)
        a.desfazer()
        XCTAssertTrue(a.naoSalvo)
    }

    func testCodificacaoIdaEVolta() throws {
        let x = Anotacao(tipo: .nota, cor: .azul, pagina: 3, texto: "Revisar", retangulo: Retangulo(x: 0.1, y: 0.2, largura: 0.05, altura: 0.05))
        let dados = try JSONEncoder().encode(x)
        XCTAssertEqual(try JSONDecoder().decode(Anotacao.self, from: dados), x)
    }
}
