import XCTest
@testable import QuokaCore

final class OCRTests: XCTestCase {
    func testPaginaSemTextoEVaziaOuSoEspacos() {
        let textos = ["Olá", "", "   \n\t", "Mundo"]
        XCTAssertEqual(OCR.paginasSemTexto(textos), [1, 2])
    }

    func testOrdemDeLeituraDeCimaParaBaixoEEsquerdaParaDireita() {
        let linhas = [
            LinhaOCR(texto: "segunda", x: 0.1, y: 0.30, largura: 0.3, altura: 0.04),
            LinhaOCR(texto: "direita", x: 0.6, y: 0.10, largura: 0.2, altura: 0.04),
            LinhaOCR(texto: "esquerda", x: 0.1, y: 0.10, largura: 0.2, altura: 0.04),
        ]
        XCTAssertEqual(OCR.ordenarLinhas(linhas).map(\.texto), ["esquerda", "direita", "segunda"])
    }

    func testPalavrasNaMesmaAlturaFicamNaMesmaLinha() {
        let linhas = [
            LinhaOCR(texto: "mundo", x: 0.5, y: 0.101, largura: 0.2, altura: 0.04),
            LinhaOCR(texto: "Olá", x: 0.1, y: 0.10, largura: 0.2, altura: 0.04),
        ]
        XCTAssertEqual(OCR.textoDaPagina(linhas), "Olá\nmundo")
    }

    func testLinhaSoEncostadaNaoEhMesmaLinha() {
        // Sobreposição pequena (menos da metade): é a linha de baixo, mesmo com x menor.
        let linhas = [
            LinhaOCR(texto: "debaixo", x: 0.0, y: 0.13, largura: 0.2, altura: 0.04),
            LinhaOCR(texto: "em cima", x: 0.5, y: 0.10, largura: 0.2, altura: 0.04),
        ]
        XCTAssertEqual(OCR.ordenarLinhas(linhas).map(\.texto), ["em cima", "debaixo"])
    }

    func testLinhasVaziasSaemDoTexto() {
        let linhas = [
            LinhaOCR(texto: "  ", x: 0.1, y: 0.1, largura: 0.2, altura: 0.04),
            LinhaOCR(texto: "texto", x: 0.1, y: 0.2, largura: 0.2, altura: 0.04),
        ]
        XCTAssertEqual(OCR.textoDaPagina(linhas), "texto")
    }

    func testCaixaDoVisionVirYPaginaComOrigemEmCima() {
        // Canto de baixo à esquerda do Vision (y = 0) vira o fundo da página em pontos.
        let caixa = OCR.caixaParaPagina(x: 0, y: 0, largura: 0.5, altura: 0.1, paginaLargura: 612, paginaAltura: 792)
        XCTAssertEqual(caixa, CaixaPagina(x: 0, y: 792 * 0.9, largura: 306, altura: 79.2))
    }

    func testCaixaNoTopoDoVisionFicaNoTopoDaPagina() {
        let caixa = OCR.caixaParaPagina(x: 0.25, y: 0.9, largura: 0.5, altura: 0.1, paginaLargura: 400, paginaAltura: 200)
        XCTAssertEqual(caixa.y, 0, accuracy: 1e-9)
        XCTAssertEqual(caixa.x, 100, accuracy: 1e-9)
        XCTAssertEqual(caixa.largura, 200, accuracy: 1e-9)
    }

    func testProgressoFicaEntreZeroEUm() {
        XCTAssertEqual(OCR.progresso(concluidas: 0, total: 0), 0)
        XCTAssertEqual(OCR.progresso(concluidas: 1, total: 4), 0.25, accuracy: 1e-9)
        XCTAssertEqual(OCR.progresso(concluidas: 9, total: 4), 1)
    }

    func testIAUsaTextoDoOCRQuandoExiste() {
        XCTAssertEqual(OCR.textoParaIA(nativo: "", ocr: "lido pelo OCR"), "lido pelo OCR")
        XCTAssertEqual(OCR.textoParaIA(nativo: "nativo", ocr: nil), "nativo")
        XCTAssertEqual(OCR.textoParaIA(nativo: "nativo", ocr: "   "), "nativo")
    }

    func testTamanhoDaFonteOcupaALargura() {
        // Texto medido com 10 pt ocupando 50; para ocupar 100 precisa de 20 pt.
        XCTAssertEqual(OCR.tamanhoFonte(larguraAlvo: 100, larguraMedida: 50, tamanhoBase: 10), 20, accuracy: 1e-9)
        // Caixa minúscula não zera a fonte.
        XCTAssertEqual(OCR.tamanhoFonte(larguraAlvo: 0.1, larguraMedida: 500, tamanhoBase: 10), 1)
        // Medida zero ou inválida cai no mínimo.
        XCTAssertEqual(OCR.tamanhoFonte(larguraAlvo: 100, larguraMedida: 0, tamanhoBase: 10), 1)
    }

    func testIdiomasDoReconhecedor() {
        XCTAssertEqual(OCR.idiomas, ["pt-BR", "en-US"])
    }

    // MARK: Tradução

    func testPrepararTiraEspacosEDevolveNilSeVazio() {
        XCTAssertEqual(Traducao.preparar("  oi \n"), Traducao.Preparado(texto: "oi", cortado: false))
        XCTAssertNil(Traducao.preparar(" \n\t "))
    }

    func testPrepararCortaNoLimiteEAvisa() {
        let resultado = Traducao.preparar("abcdef", limite: 4)
        XCTAssertEqual(resultado, Traducao.Preparado(texto: "abcd", cortado: true))
    }

    func testPrepararNaoQuebraEmojiNoMeioDoLimite() {
        let resultado = Traducao.preparar("👍👍👍", limite: 2)
        XCTAssertEqual(resultado?.texto, "👍👍")
        XCTAssertEqual(resultado?.cortado, true)
    }

    func testDestinoPadraoEPtBR() {
        XCTAssertEqual(Traducao.destino(codigo: nil).codigo, "pt-BR")
        XCTAssertEqual(Traducao.destino(codigo: "xx").codigo, "pt-BR")
        XCTAssertEqual(Traducao.destino(codigo: "fr").nome, "Francês")
    }
}
