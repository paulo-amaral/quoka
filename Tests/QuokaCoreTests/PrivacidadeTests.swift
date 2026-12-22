import XCTest
@testable import QuokaCore

final class PrivacidadeTests: XCTestCase {
    func testModosLocaisFicamNoMac() {
        XCTAssertFalse(Privacidade.indicador(modo: .aparelho, usado: nil).saiDoMac)
        XCTAssertFalse(Privacidade.indicador(modo: .ollama, usado: nil).saiDoMac)
        XCTAssertEqual(Privacidade.indicador(modo: .ollama, usado: nil).texto, "Neste Mac")
    }

    func testChavePropriaSaiDoMac() {
        let i = Privacidade.indicador(modo: .apiUsuario, usado: nil)
        XCTAssertTrue(i.saiDoMac)
        XCTAssertEqual(i.simbolo, "arrow.up.forward.app")
        XCTAssertEqual(i.texto, "Envia para o seu servidor")
    }

    func testAutomaticoSemRespostaNaoAfirma() {
        let i = Privacidade.indicador(modo: .automatico, usado: nil)
        XCTAssertFalse(i.saiDoMac)
        XCTAssertEqual(i.texto, "Escolhe ao perguntar")
    }

    func testRespostaUsadaTemPrioridadeSobreOModo() {
        let i = Privacidade.indicador(modo: .automatico, usado: .apiUsuario)
        XCTAssertTrue(i.saiDoMac)
        XCTAssertEqual(Privacidade.indicador(modo: .apiUsuario, usado: .aparelho).saiDoMac, false)
    }
}
