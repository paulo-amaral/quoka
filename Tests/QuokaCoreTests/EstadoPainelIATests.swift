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

    func testTextoAssinaturaECobranca() {
        XCTAssertEqual(
            EstadoPainelIA.textoAssinatura(provedor: nil, assinatura: .chatGPT),
            "Usando o seu plano ChatGPT · Gerir uso"
        )
        XCTAssertEqual(
            EstadoPainelIA.textoAssinatura(provedor: nil, assinatura: .claude),
            "Usando a sua assinatura Claude via Claude Code"
        )
        XCTAssertEqual(
            EstadoPainelIA.textoAssinatura(provedor: .apiUsuario),
            "Cobrado pelo seu provedor"
        )
        XCTAssertNil(EstadoPainelIA.textoAssinatura(provedor: .ollama))
        XCTAssertNil(EstadoPainelIA.textoAssinatura(provedor: .aparelho))
    }

    func testBoasVindasChatGPT() {
        XCTAssertEqual(
            EstadoPainelIA.boasVindasChatGPT(email: "ana@exemplo.com"),
            "Ligado como ana@exemplo.com. As perguntas usam o seu plano ChatGPT."
        )
        XCTAssertFalse(EstadoPainelIA.mostrarBoasVindasChatGPT(flagAtiva: false, conectado: true, jaDispensada: false))
        XCTAssertTrue(EstadoPainelIA.mostrarBoasVindasChatGPT(flagAtiva: true, conectado: true, jaDispensada: false))
        XCTAssertFalse(EstadoPainelIA.mostrarBoasVindasChatGPT(flagAtiva: true, conectado: true, jaDispensada: true))
    }

    func testAcoesErroAssinatura() {
        XCTAssertEqual(CodigoErroAssinatura.usageLimit.acao, .gerirUso)
        XCTAssertEqual(CodigoErroAssinatura.usageLimit.acao.titulo, "Gerir uso")
        XCTAssertEqual(CodigoErroAssinatura.signedOut.acao, .continuarChatGPT)
        XCTAssertEqual(CodigoErroAssinatura.signedOut.acao.titulo, "Continuar com ChatGPT")
        XCTAssertEqual(AcaoErroIA.preferencias.titulo, "Abrir Preferências de IA…")
    }
}
