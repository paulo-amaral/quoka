import XCTest
@testable import QuokaCore

final class PrivacidadeTests: XCTestCase {
    func testModosLocaisFicamNoMac() {
        XCTAssertFalse(Privacidade.indicador(modo: .aparelho, usado: nil).saiDoMac)
        XCTAssertFalse(Privacidade.indicador(modo: .ollama, usado: nil).saiDoMac)
        XCTAssertEqual(Privacidade.indicador(modo: .ollama, usado: nil).texto, "Neste Mac")
        XCTAssertFalse(Privacidade.indicador(modo: .lmStudio, usado: nil, lmStudioLocal: true).saiDoMac)
        XCTAssertEqual(Privacidade.indicador(modo: .lmStudio, usado: nil, lmStudioLocal: true).texto, "Neste Mac")
    }

    func testLMStudioRemotoSaiDoMac() {
        let i = Privacidade.indicador(modo: .lmStudio, usado: nil, lmStudioLocal: false)
        XCTAssertTrue(i.saiDoMac)
        XCTAssertEqual(i.texto, "Envia para o seu servidor")
    }

    func testOpenAIAnthropicECompatSaiDoMac() {
        let openai = Privacidade.indicador(modo: .openAI, usado: nil)
        XCTAssertTrue(openai.saiDoMac)
        XCTAssertEqual(openai.texto, "Envia para OpenAI")

        let anthropic = Privacidade.indicador(modo: .anthropic, usado: nil)
        XCTAssertTrue(anthropic.saiDoMac)
        XCTAssertEqual(anthropic.texto, "Envia para Anthropic")

        let compat = Privacidade.indicador(modo: .apiUsuario, usado: nil, apiLocal: false)
        XCTAssertTrue(compat.saiDoMac)
        XCTAssertEqual(compat.simbolo, "arrow.up.forward.app")
        XCTAssertEqual(compat.texto, "Envia para o seu servidor")
    }

    func testEhLocalhost() {
        XCTAssertTrue(Privacidade.ehLocalhost("http://localhost:1234/v1"))
        XCTAssertTrue(Privacidade.ehLocalhost("http://127.0.0.1:1234/v1"))
        XCTAssertFalse(Privacidade.ehLocalhost("https://api.openai.com/v1"))
    }

    func testAutomaticoSemRespostaNaoAfirma() {
        let i = Privacidade.indicador(modo: .automatico, usado: nil)
        XCTAssertFalse(i.saiDoMac)
        XCTAssertEqual(i.texto, "Escolhe ao perguntar")
    }

    func testRespostaUsadaTemPrioridadeSobreOModo() {
        let i = Privacidade.indicador(modo: .automatico, usado: .openAI)
        XCTAssertTrue(i.saiDoMac)
        XCTAssertEqual(Privacidade.indicador(modo: .openAI, usado: .aparelho).saiDoMac, false)
    }
}
