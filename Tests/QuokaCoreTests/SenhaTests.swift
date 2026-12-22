import XCTest
@testable import QuokaCore

final class SenhaTests: XCTestCase {
    func testSenhaVaziaEhRecusada() {
        XCTAssertEqual(RegrasSenha.validar(senha: "", confirmacao: ""), .vazia)
    }

    func testConfirmacaoDiferenteEhRecusada() {
        XCTAssertEqual(RegrasSenha.validar(senha: "abc", confirmacao: "abd"), .confirmacaoDiferente)
    }

    func testEspacoConta() {
        XCTAssertEqual(RegrasSenha.validar(senha: "abc ", confirmacao: "abc"), .confirmacaoDiferente)
    }

    func testSenhaValidaNaoRetornaErro() {
        XCTAssertNil(RegrasSenha.validar(senha: "segredo1", confirmacao: "segredo1"))
    }

    func testMensagensEmPortugues() {
        XCTAssertEqual(RegrasSenha.Erro.vazia.mensagem, "Digite uma senha.")
        XCTAssertEqual(RegrasSenha.Erro.confirmacaoDiferente.mensagem, "As senhas não são iguais.")
    }
}
