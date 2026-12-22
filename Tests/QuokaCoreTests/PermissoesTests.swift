import XCTest
@testable import QuokaCore

final class PermissoesTests: XCTestCase {
    func testPadraoPermiteImprimirECopiarSemEditar() {
        let p = Permissoes()
        XCTAssertTrue(p.imprimir)
        XCTAssertTrue(p.copiarTexto)
        XCTAssertFalse(p.editar)
    }

    func testBitsSomenteLeitura() {
        // Só imprimir (bit 1): sem copiar texto e sem editar.
        XCTAssertEqual(Permissoes.somenteLeitura.bits, 1 << 1)
    }

    func testBitsComEdicaoLiberaAlteracoesEFormularios() {
        let p = Permissoes(imprimir: false, copiarTexto: false, editar: true)
        XCTAssertNotEqual(p.bits & (1 << 2), 0)
        XCTAssertNotEqual(p.bits & (1 << 7), 0)
        XCTAssertEqual(p.bits & (1 << 1), 0)
    }

    func testIdaEVoltaPreservaAsTresEscolhas() {
        for imprimir in [true, false] {
            for copiar in [true, false] {
                for editar in [true, false] {
                    let original = Permissoes(imprimir: imprimir, copiarTexto: copiar, editar: editar)
                    let lido = Permissoes(bits: original.bits)
                    XCTAssertEqual(lido.imprimir, imprimir)
                    XCTAssertEqual(lido.copiarTexto, copiar)
                    XCTAssertEqual(lido.editar, editar)
                }
            }
        }
    }
}
