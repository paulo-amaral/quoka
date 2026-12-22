import XCTest
@testable import QuokaCore

final class DesenhoTests: XCTestCase {
    func testEspessurasDeReferencia() {
        XCTAssertEqual(EspessuraDesenho.fina.pontos, 1.0)
        XCTAssertEqual(EspessuraDesenho.media.pontos, 2.5)
        XCTAssertEqual(EspessuraDesenho.grossa.pontos, 5.0)
    }

    func testCoresComPaletaENomes() {
        XCTAssertEqual(CorDesenho.allCases.count, 5)
        XCTAssertEqual(CorDesenho.preto.hex, "#2F2A26")
        XCTAssertEqual(CorDesenho.azul.nome, "Azul")
        XCTAssertEqual(CorDesenho.vermelho.nome, "Vermelho")
        XCTAssertEqual(CorDesenho.verde.nome, "Verde")
        XCTAssertEqual(CorDesenho.roxo.nome, "Roxo")
    }

    func testEstadoInicial() {
        let e = EstadoDesenho()
        XCTAssertFalse(e.ativo)
        XCTAssertEqual(e.ferramenta, .caneta)
        XCTAssertEqual(e.espessura, .media)
        XCTAssertEqual(e.cor, .preto)
    }
}
