import XCTest
@testable import QuokaCore

/// Perguntar sobre todas as abas abertas: contexto com o nome de cada documento, citação "(Nome, p. N)"
/// e escolha de trechos que não deixa um documento longo tomar o espaço dos outros.
final class VariosDocumentosTests: XCTestCase {
    func testContextoIdentificaODocumentoDeCadaTrecho() {
        let contexto = Montagem.contexto([
            Trecho(pagina: 2, texto: "Prazo de 30 dias", documento: "Contrato"),
            Trecho(pagina: 5, texto: "Sem prazo", documento: nil),
        ])
        XCTAssertTrue(contexto.contains("[Contrato, p. 2]\nPrazo de 30 dias"))
        XCTAssertTrue(contexto.contains("[p. 5]\nSem prazo"))
    }

    func testPerguntaComVariosDocumentosListaOsNomesEPedeCitacaoComNome() {
        let prompt = Montagem.perguntaVarios("Qual o prazo?", documentos: ["Contrato", "Aditivo"],
                                             trechos: [Trecho(pagina: 1, texto: "x", documento: "Contrato")])
        XCTAssertTrue(prompt.sistema.contains("(Nome, p. N)"))
        XCTAssertTrue(prompt.usuario.contains("Documentos abertos: Contrato; Aditivo"))
        XCTAssertTrue(prompt.usuario.hasSuffix("Pergunta: Qual o prazo?"))
    }

    func testCitacaoComNomeDeDocumentoViraReferenciaAoDocumento() {
        let segmentos = Citacoes.segmentos("Vence em março (Aditivo, p. 3) e em abril (p. 2).",
                                           documentos: ["Contrato", "Aditivo"])
        XCTAssertEqual(segmentos, [
            .texto("Vence em março ("), .paginaDe(documento: "Aditivo", pagina: 3),
            .texto(") e em abril ("), .pagina(2), .texto(")."),
        ])
    }

    func testNomeDesconhecidoContinuaComoTextoEPaginaComum() {
        let segmentos = Citacoes.segmentos("(Outro, p. 4)", documentos: ["Contrato"])
        XCTAssertEqual(segmentos, [.texto("(Outro, "), .pagina(4), .texto(")")])
    }

    func testNomeMaisLongoGanhaDoPrefixo() {
        let segmentos = Citacoes.segmentos("(Contrato 2, p. 1)", documentos: ["Contrato", "Contrato 2"])
        XCTAssertEqual(segmentos, [.texto("("), .paginaDe(documento: "Contrato 2", pagina: 1), .texto(")")])
    }

    func testCadaDocumentoRecebeParteDoOrcamento() {
        let longo = (1...40).map { Trecho(pagina: $0, texto: String(repeating: "prazo contrato ", count: 20), documento: "A") }
        let curto = [Trecho(pagina: 1, texto: "aditivo muda o prazo", documento: "B")]
        let escolhidos = Relevancia.selecionarPorDocumento(consulta: "prazo", grupos: [longo, curto], orcamento: 2000)
        XCTAssertTrue(escolhidos.contains { $0.documento == "B" })
        XCTAssertTrue(escolhidos.contains { $0.documento == "A" })
    }

    func testNomesRepetidosGanhamNumero() {
        XCTAssertEqual(Montagem.nomesUnicos(["Contrato", "Contrato", "Aditivo"]), ["Contrato", "Contrato (2)", "Aditivo"])
    }

    func testRespostaSemMarkdown() {
        let bruto = "## Prazos\n\n**Vencimento:** 12/03 (p. 1)\n- primeiro item\n  * subitem\n---\nUse `x`."
        XCTAssertEqual(TextoResposta.semMarkdown(bruto),
                       "Prazos\n\nVencimento: 12/03 (p. 1)\n• primeiro item\n  • subitem\nUse x.")
    }

    func testRegrasPedemTextoSimples() {
        XCTAssertTrue(Montagem.regrasPergunta.contains("não formata Markdown"))
        XCTAssertTrue(Montagem.regrasVarios.contains("não formata Markdown"))
    }
}
