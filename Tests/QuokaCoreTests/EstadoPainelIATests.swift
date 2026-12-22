import XCTest
@testable import QuokaCore

final class EstadoPainelIATests: XCTestCase {
    func testChipTrechoCurtoEMaximo90Caracteres() {
        let curto = TrechoSelecionadoIA(pagina: 4, texto: "  Prazo de entrega. \n")
        XCTAssertEqual(curto.textoChip, "p. 4: “Prazo de entrega.”")

        let longo = TrechoSelecionadoIA(pagina: 12, texto: String(repeating: "a", count: 120))
        let expected = "p. 12: “" + String(repeating: "a", count: 89) + "…”"
        XCTAssertEqual(longo.textoChip, expected)
    }

    func testTextoProgressoLimitaAoTotal() {
        XCTAssertEqual(EstadoPainelIA.textoProgresso(atual: 3, total: 10), "A procurar no texto · 3 / 10 páginas")
        XCTAssertEqual(EstadoPainelIA.textoProgresso(atual: 15, total: 10), "A procurar no texto · 10 / 10 páginas")
        XCTAssertEqual(EstadoPainelIA.textoProgresso(atual: -1, total: 0), "A procurar no texto · 0 / 1 páginas")
    }

    func testTextoCobrancaPorProvedor() {
        XCTAssertEqual(EstadoPainelIA.textoCobranca(provedor: .openAI, saiDoMac: true), "Cobrado pelo seu provedor")
        XCTAssertEqual(EstadoPainelIA.textoCobranca(provedor: .anthropic, saiDoMac: true), "Cobrado pelo seu provedor")
        XCTAssertEqual(EstadoPainelIA.textoCobranca(provedor: .apiUsuario, saiDoMac: true), "Cobrado pelo seu provedor")
        XCTAssertNil(EstadoPainelIA.textoCobranca(provedor: .apiUsuario, saiDoMac: false))
        XCTAssertEqual(EstadoPainelIA.textoCobranca(provedor: .claudeCode, saiDoMac: true), "Usa o seu plano")
        XCTAssertEqual(EstadoPainelIA.textoCobranca(provedor: .chatGPT, saiDoMac: true), "Usa o seu plano")
        XCTAssertNil(EstadoPainelIA.textoCobranca(provedor: .lmStudio, saiDoMac: false))
        XCTAssertNil(EstadoPainelIA.textoCobranca(provedor: .ollama, saiDoMac: false))
        XCTAssertNil(EstadoPainelIA.textoCobranca(provedor: .aparelho, saiDoMac: false))
    }
}
