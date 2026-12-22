import XCTest
@testable import QuokaCore

final class ImagensTests: XCTestCase {
    func testPaginasVazioRetornaTodas() throws {
        XCTAssertEqual(try Imagens.paginas("", total: 4), [0, 1, 2, 3])
        XCTAssertEqual(try Imagens.paginas("1-2, 4", total: 4), [0, 1, 3])
    }

    func testTamanhoEmPixelsPorDPI() {
        let p72 = Imagens.tamanhoEmPixels(paginaLarguraPt: 612, paginaAlturaPt: 792, dpi: .dpi72)
        XCTAssertEqual(p72.largura, 612)
        XCTAssertEqual(p72.altura, 792)

        let p300 = Imagens.tamanhoEmPixels(paginaLarguraPt: 612, paginaAlturaPt: 792, dpi: .dpi300)
        XCTAssertEqual(p300.largura, 2550)
        XCTAssertEqual(p300.altura, 3300)
    }

    func testNomeArquivoComZerosAEsquerda() {
        XCTAssertEqual(
            Imagens.nomeArquivoExportado(base: "doc", pagina: 3, totalPaginas: 120, formato: .png),
            "doc-p003.png"
        )
        XCTAssertEqual(
            Imagens.nomeArquivoExportado(base: "doc", pagina: 2, totalPaginas: 5, formato: .jpeg),
            "doc-p02.jpeg"
        )
    }

    func testQuadroAjustadoComoImagemEA4() {
        let como = Imagens.quadroAjustado(imagemLargura: 800, imagemAltura: 600, destino: .comoImagem)
        XCTAssertEqual(como.paginaLargura, 800)
        XCTAssertEqual(como.paginaAltura, 600)
        XCTAssertEqual(como.x, 0)
        XCTAssertEqual(como.y, 0)

        let a4 = Imagens.quadroAjustado(imagemLargura: 1000, imagemAltura: 1000, destino: .a4)
        XCTAssertEqual(a4.paginaLargura, 595)
        XCTAssertEqual(a4.paginaAltura, 842)
        XCTAssertEqual(a4.largura, a4.altura, accuracy: 0.01)
        XCTAssertGreaterThanOrEqual(a4.x, 24)
        XCTAssertGreaterThanOrEqual(a4.y, 24)
    }

    func testCompressaoEFormatacaoDeTamanho() {
        XCTAssertEqual(NivelCompressao.baixo.qualidadeJPEG, 0.85)
        XCTAssertEqual(NivelCompressao.medio.dpiMaximo, 150)
        XCTAssertEqual(NivelCompressao.alto.dpiMaximo, 96)
        XCTAssertEqual(Imagens.reducaoPercentual(antes: 1000, depois: 250), 75)
        XCTAssertEqual(Imagens.formatarTamanho(512), "512 B")
        XCTAssertEqual(Imagens.formatarTamanho(2048), "2 KB")
        XCTAssertEqual(Imagens.formatarTamanho(2 * 1024 * 1024), "2.0 MB")
    }
}
