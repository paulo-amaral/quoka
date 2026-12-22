import XCTest
@testable import QuokaCore

final class MarcasTests: XCTestCase {
    private let largura = 612.0
    private let altura = 792.0

    func testPosicoesDosSeisLugares() {
        let (w, h) = (100.0, 20.0)
        let cases: [(PosicaoMarca, Double, Double)] = [
            (.cimaEsquerda, 36, 36),
            (.cimaCentro, (612 - 100) / 2, 36),
            (.cimaDireita, 612 - 36 - 100, 36),
            (.baixoEsquerda, 36, 792 - 36 - 20),
            (.baixoCentro, (612 - 100) / 2, 792 - 36 - 20),
            (.baixoDireita, 612 - 36 - 100, 792 - 36 - 20),
        ]
        for (posicao, x, y) in cases {
            let p = posicao.origem(paginaLargura: largura, paginaAltura: altura, larguraMarca: w, alturaMarca: h)
            XCTAssertEqual(p.x, x, accuracy: 0.001, "x de \(posicao)")
            XCTAssertEqual(p.y, y, accuracy: 0.001, "y de \(posicao)")
        }
        XCTAssertEqual(PosicaoMarca.allCases.count, 6)
    }

    func testFormatosDoNumero() {
        XCTAssertEqual(FormatoNumero.simples.texto(numero: 3, total: 10), "3")
        XCTAssertEqual(FormatoNumero.deTotal.texto(numero: 3, total: 10), "3 de 10")
        XCTAssertEqual(FormatoNumero.pagina.texto(numero: 3, total: 10), "Página 3")
    }

    func testNumeracaoInicial() {
        XCTAssertEqual(Marcas.numero(indice: 0, inicial: 1), 1)
        XCTAssertEqual(Marcas.numero(indice: 4, inicial: 10), 14)
    }

    func testIntervaloVazioEhTodas() throws {
        XCTAssertEqual(try Marcas.paginas("", total: 4), [0, 1, 2, 3])
        XCTAssertEqual(try Marcas.paginas("   ", total: 3), [0, 1, 2])
    }

    func testIntervaloCitadoVira0Based() throws {
        XCTAssertEqual(try Marcas.paginas("2-3", total: 5), [1, 2])
        XCTAssertEqual(try Marcas.paginas("1,3", total: 5), [0, 2])
    }

    func testVariaveisDoCabecalho() {
        let texto = Marcas.preencher("{arquivo} · {pagina}/{total} · {data}", pagina: 2, total: 9, data: "22/12/2026", arquivo: "contrato.pdf")
        XCTAssertEqual(texto, "contrato.pdf · 2/9 · 22/12/2026")
    }

    func testVariavelDesconhecidaFicaComoEsta() {
        XCTAssertEqual(Marcas.preencher("{nada} {pagina}", pagina: 1, total: 1, data: "", arquivo: ""), "{nada} 1")
    }

    func testMosaicoCobreAPaginaSemSairDela() {
        let pontos = Marcas.mosaico(paginaLargura: largura, paginaAltura: altura, larguraMarca: 100, alturaMarca: 20)
        // Passo de 172 na largura e de 92 na altura: 3 colunas e 9 linhas.
        XCTAssertEqual(pontos.count, 27)
        XCTAssertEqual(pontos.first?.x ?? -1, 84, accuracy: 0.001)
        for p in pontos {
            XCTAssertGreaterThanOrEqual(p.x, 0)
            XCTAssertLessThanOrEqual(p.x + 100, largura + 0.001)
            XCTAssertGreaterThanOrEqual(p.y, 0)
            XCTAssertLessThanOrEqual(p.y + 20, altura + 0.001)
        }
    }

    func testMosaicoComMarcaInvalidaEVazio() {
        XCTAssertTrue(Marcas.mosaico(paginaLargura: largura, paginaAltura: altura, larguraMarca: 0, alturaMarca: 20).isEmpty)
    }

    func testCentroDaMarca() {
        let p = Marcas.centro(paginaLargura: largura, paginaAltura: altura, larguraMarca: 100, alturaMarca: 20)
        XCTAssertEqual(p.x, 256, accuracy: 0.001)
        XCTAssertEqual(p.y, 386, accuracy: 0.001)
    }

    func testCarimbosProntosTextos() {
        XCTAssertEqual(CarimboPronto.aprovado.texto(hoje: Date()), "APROVADO")
        XCTAssertEqual(CarimboPronto.rascunho.texto(hoje: Date()), "RASCUNHO")
        XCTAssertEqual(CarimboPronto.confidencial.texto(hoje: Date()), "CONFIDENCIAL")
        XCTAssertEqual(CarimboPronto.pago.texto(hoje: Date()), "PAGO")
        XCTAssertEqual(CarimboPronto.data.rotulo, "Data de hoje")
    }

    func testDataCurtaNoFormatoBrasileiro() {
        let data = DateComponents(calendar: Calendar(identifier: .gregorian), year: 2026, month: 12, day: 22).date!
        XCTAssertEqual(Marcas.dataCurta(data), "22/12/2026")
        XCTAssertEqual(CarimboPronto.data.texto(hoje: data), "22/12/2026")
    }

    func testMetadadosVazioViraNil() {
        XCTAssertNil(Metadados.valor("   "))
        XCTAssertEqual(Metadados.valor("  Título  "), "Título")
    }

    func testPalavrasChaveSemItensVazios() {
        XCTAssertEqual(Metadados.palavrasChave(" PDF, , OCR ,marcas,"), ["PDF", "OCR", "marcas"])
        XCTAssertTrue(Metadados.palavrasChave(" , ").isEmpty)
    }
}
