import XCTest
@testable import QuokaCore

final class PosicionamentoTests: XCTestCase {
    private func dentroDaPagina(_ r: Retangulo) -> Bool {
        r.x >= 0 && r.y >= 0 && r.x + r.largura <= 1.0000001 && r.y + r.altura <= 1.0000001
    }

    func testInicialCentralizadoComProporcao() {
        let r = Posicionamento.inicial(largura: 0.4, proporcaoImagem: 2)
        XCTAssertEqual(r.largura, 0.4, accuracy: 1e-9)
        XCTAssertEqual(r.altura, 0.2, accuracy: 1e-9)
        XCTAssertEqual(r.x, 0.3, accuracy: 1e-9)
        XCTAssertEqual(r.y, 0.4, accuracy: 1e-9)
    }

    func testArrastarNaoSaiDaPagina() {
        let r = Retangulo(x: 0.8, y: 0.9, largura: 0.3, altura: 0.2)
        let movido = Posicionamento.arrastar(r, dx: 0.5, dy: 0.5)
        XCTAssertEqual(movido.x, 0.7, accuracy: 1e-9)
        XCTAssertEqual(movido.y, 0.8, accuracy: 1e-9)
        XCTAssertTrue(dentroDaPagina(movido))
    }

    func testArrastarParaTrasNaoFicaNegativo() {
        let r = Retangulo(x: 0.1, y: 0.1, largura: 0.2, altura: 0.2)
        let movido = Posicionamento.arrastar(r, dx: -1, dy: -1)
        XCTAssertEqual(movido.x, 0, accuracy: 1e-9)
        XCTAssertEqual(movido.y, 0, accuracy: 1e-9)
    }

    func testRedimensionarMantemProporcao() {
        let r = Retangulo(x: 0.1, y: 0.1, largura: 0.2, altura: 0.1)
        let novo = Posicionamento.redimensionar(r, novaLargura: 0.4, proporcaoImagem: 2)
        XCTAssertEqual(novo.largura, 0.4, accuracy: 1e-9)
        XCTAssertEqual(novo.altura, 0.2, accuracy: 1e-9)
    }

    func testRedimensionarRespeitaBordaDaPagina() {
        let r = Retangulo(x: 0.5, y: 0.5, largura: 0.2, altura: 0.1)
        let novo = Posicionamento.redimensionar(r, novaLargura: 0.9, proporcaoImagem: 1)
        XCTAssertTrue(dentroDaPagina(novo))
        XCTAssertEqual(novo.largura, 0.5, accuracy: 1e-9)
        XCTAssertEqual(novo.altura, 0.5, accuracy: 1e-9)
    }

    func testRedimensionarTemTamanhoMinimo() {
        let r = Retangulo(x: 0.1, y: 0.1, largura: 0.2, altura: 0.1)
        let novo = Posicionamento.redimensionar(r, novaLargura: 0.001, proporcaoImagem: 1)
        XCTAssertEqual(novo.largura, Posicionamento.larguraMinima, accuracy: 1e-9)
    }
}
