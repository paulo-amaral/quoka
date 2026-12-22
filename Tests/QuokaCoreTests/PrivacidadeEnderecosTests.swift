import XCTest
@testable import QuokaCore

final class PrivacidadeEnderecosTests: XCTestCase {
    func testSoLocalhostDeVerdadeEhLocal() {
        XCTAssertTrue(Privacidade.ehLocalhost("http://localhost:1234/v1"))
        XCTAssertTrue(Privacidade.ehLocalhost("http://127.0.0.1:1234/v1"))
        XCTAssertFalse(Privacidade.ehLocalhost("http://localhost.evil.com/v1"))
        XCTAssertFalse(Privacidade.ehLocalhost("http://127.0.0.1.nip.io/v1"))
        XCTAssertFalse(Privacidade.ehLocalhost("lixo"))
    }

    func testEsquemasRecusados() {
        XCTAssertNil(FormatoCompativel.urlChat(base: "ftp://localhost/v1"))
        XCTAssertNil(FormatoCompativel.urlChat(base: "http://exemplo.com/v1"))
        XCTAssertNil(FormatoCompativel.urlChat(base: "http://localhost.evil.com/v1"))
        XCTAssertNotNil(FormatoCompativel.urlChat(base: "https://exemplo.com/v1"))
        XCTAssertNotNil(FormatoCompativel.urlChat(base: "http://localhost:1234/v1/"))
    }

    func testJSONMalformadoLancaErroSemTravar() {
        let lixo = Data("{nao e json".utf8)
        XCTAssertThrowsError(try FormatoCompativel.textoDaResposta(lixo))
        XCTAssertThrowsError(try FormatoCompativel.modelosDaResposta(lixo))
        XCTAssertThrowsError(try FormatoAnthropic.textoDaResposta(lixo))
        XCTAssertThrowsError(try FormatoOllama.interpretarLinha(lixo))
        XCTAssertThrowsError(try FormatoAnthropic.interpretarLinhaSSE("data: {quebrado"))
    }
}
