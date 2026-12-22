import XCTest
@testable import QuokaCore

/// Provedor falso: responde com o que foi configurado e guarda os prompts recebidos.
final class ProvedorFalso: ProvedorIA, @unchecked Sendable {
    let tipo: TipoProvedorIA
    let orcamentoCaracteres: Int
    var respostas: [String]
    private(set) var recebidos: [Prompt] = []
    var erro: Error?

    init(tipo: TipoProvedorIA = .aparelho, orcamento: Int = 4000, respostas: [String] = ["ok"]) {
        self.tipo = tipo
        self.orcamentoCaracteres = orcamento
        self.respostas = respostas
    }

    func responder(_ prompt: Prompt) async throws -> String {
        recebidos.append(prompt)
        if let erro { throw erro }
        return respostas.isEmpty ? "" : respostas.removeFirst()
    }
}

final class TrechosTests: XCTestCase {
    func testPaginaVaziaNaoGeraTrecho() {
        XCTAssertEqual(Trechos.porPagina(["", "   "]), [])
    }

    func testNumeroDaPaginaComecaEmUm() {
        let t = Trechos.porPagina(["primeira", "segunda"])
        XCTAssertEqual(t.map(\.pagina), [1, 2])
    }

    func testPaginaLongaEhDivididaEmPalavras() {
        let texto = Array(repeating: "palavra", count: 30).joined(separator: " ")
        let t = Trechos.porPagina([texto], tamanhoMaximo: 50)
        XCTAssertGreaterThan(t.count, 1)
        XCTAssertTrue(t.allSatisfy { $0.texto.count <= 50 && $0.pagina == 1 })
        XCTAssertTrue(t.allSatisfy { $0.texto.split(separator: " ").allSatisfy { $0 == "palavra" } })
    }
}

final class RelevanciaTests: XCTestCase {
    func testTokensIgnoramAcentoCaixaEPalavrasVazias() {
        XCTAssertEqual(Relevancia.tokens("Qual é o PRAZO de Pagamento?"), ["prazo", "pagamento"])
    }

    func testEscolheTrechoComPalavraDaPergunta() {
        let trechos = [
            Trecho(pagina: 1, texto: "Capítulo sobre clima e chuva"),
            Trecho(pagina: 2, texto: "O prazo de entrega é de trinta dias"),
            Trecho(pagina: 3, texto: "Lista de contatos da equipe")
        ]
        let escolhidos = Relevancia.selecionar(consulta: "qual o prazo de entrega", trechos: trechos, orcamento: 1000)
        XCTAssertEqual(escolhidos.map(\.pagina), [2])
    }

    func testSemPalavraEmComumDevolveVazio() {
        let trechos = [Trecho(pagina: 1, texto: "texto sobre gatos")]
        XCTAssertEqual(Relevancia.selecionar(consulta: "computador quântico", trechos: trechos, orcamento: 1000), [])
    }

    func testPerguntaSemPalavrasUteisDevolveInicio() {
        let trechos = [Trecho(pagina: 1, texto: "primeiro"), Trecho(pagina: 2, texto: "segundo")]
        let escolhidos = Relevancia.selecionar(consulta: "o que é?", trechos: trechos, orcamento: 1000)
        XCTAssertEqual(escolhidos.map(\.pagina), [1, 2])
    }

    func testRespeitaOrcamentoDeCaracteres() {
        let trechos = [
            Trecho(pagina: 1, texto: String(repeating: "prazo ", count: 20)),
            Trecho(pagina: 2, texto: "prazo curto")
        ]
        let escolhidos = Relevancia.selecionar(consulta: "prazo", trechos: trechos, orcamento: 20)
        XCTAssertLessThanOrEqual(escolhidos.reduce(0) { $0 + $1.texto.count }, 20)
        XCTAssertEqual(escolhidos.map(\.pagina), [2])
    }

    func testResultadoFicaEmOrdemDePagina() {
        let trechos = [
            Trecho(pagina: 1, texto: "contrato"),
            Trecho(pagina: 2, texto: "outro assunto"),
            Trecho(pagina: 3, texto: "contrato contrato")
        ]
        let escolhidos = Relevancia.selecionar(consulta: "contrato", trechos: trechos, orcamento: 1000)
        XCTAssertEqual(escolhidos.map(\.pagina), [1, 3])
    }

    func testOrcamentoZeroNaoEscolhe() {
        XCTAssertEqual(Relevancia.selecionar(consulta: "x", trechos: [Trecho(pagina: 1, texto: "x")], orcamento: 0), [])
    }
}

final class MontagemTests: XCTestCase {
    func testPerguntaTemRegrasDeCitacaoERecusa() {
        let p = Montagem.pergunta("Qual o prazo?", trechos: [Trecho(pagina: 12, texto: "prazo de 30 dias")])
        XCTAssertTrue(p.sistema.contains("(p. N)"))
        XCTAssertTrue(p.sistema.contains("somente"))
        XCTAssertTrue(p.sistema.contains("não encontrei") || p.sistema.contains("não encontrou") || p.sistema.contains("não"))
        XCTAssertTrue(p.usuario.contains("[p. 12]"))
        XCTAssertTrue(p.usuario.contains("Pergunta: Qual o prazo?"))
    }

    func testPerguntaSemTrechosAvisaModelo() {
        let p = Montagem.pergunta("x", trechos: [])
        XCTAssertTrue(p.usuario.contains("Nenhum trecho"))
    }

    func testPerguntaRemoveEspacosDasPontas() {
        let p = Montagem.pergunta("  oi  \n", trechos: [])
        XCTAssertTrue(p.usuario.hasSuffix("Pergunta: oi"))
    }

    func testResumoFinalJuntaParciais() {
        let p = Montagem.resumoFinal(["um", "dois"])
        XCTAssertTrue(p.usuario.contains("um"))
        XCTAssertTrue(p.usuario.contains("dois"))
        XCTAssertTrue(p.usuario.contains("---"))
    }
}

final class CitacoesTests: XCTestCase {
    func testSeparaTextoEPagina() {
        XCTAssertEqual(Citacoes.segmentos("O prazo é 30 dias (p. 12)."),
                       [.texto("O prazo é 30 dias ("), .pagina(12), .texto(").")])
    }

    func testAceitaVariacoes() {
        XCTAssertEqual(Citacoes.paginas("a (p.3) b (pág. 4) c (págs. 5) d (P. 6)"), [3, 4, 5, 6])
    }

    func testPaginasSemRepetirEKeepOrdem() {
        XCTAssertEqual(Citacoes.paginas("p. 9 e p. 2 e p. 9"), [9, 2])
    }

    func testNaoPegaPalavraQueTerminaEmP() {
        XCTAssertEqual(Citacoes.paginas("ap. 12 e grupo. 4"), [])
    }

    func testZeroNaoEhPagina() {
        XCTAssertEqual(Citacoes.paginas("p. 0"), [])
    }

    func testTextoSemCitacao() {
        XCTAssertEqual(Citacoes.segmentos("nada aqui"), [.texto("nada aqui")])
    }
}

final class ResumidorTests: XCTestCase {
    func testDocumentoCabeNumUnicoPedido() async throws {
        let p = ProvedorFalso(orcamento: 10_000, respostas: ["- tópico (p. 1)"])
        let r = try await Resumidor.resumir([Trecho(pagina: 1, texto: "texto")], provedor: p)
        XCTAssertEqual(r, "- tópico (p. 1)")
        XCTAssertEqual(p.recebidos.count, 1)
    }

    func testDocumentoGrandeUsaLotesEDepoisJunta() async throws {
        let trechos = (1...6).map { Trecho(pagina: $0, texto: String(repeating: "a", count: 1000)) }
        // orçamento 2500 - margem 1500 = 1000: cada lote cabe em um trecho, 6 lotes + 1 junção
        let p = ProvedorFalso(orcamento: 2500, respostas: (1...7).map { "r\($0)" })
        let r = try await Resumidor.resumir(trechos, provedor: p)
        XCTAssertEqual(p.recebidos.count, 7)
        XCTAssertEqual(r, "r7")
        XCTAssertTrue(p.recebidos.last!.usuario.contains("r1"))
    }

    func testRespostaVaziaEhErro() async {
        let p = ProvedorFalso(orcamento: 10_000, respostas: ["   "])
        do {
            _ = try await Resumidor.resumir([Trecho(pagina: 1, texto: "x")], provedor: p)
            XCTFail("esperava erro")
        } catch {
            XCTAssertEqual(error as? ErroIA, .respostaVazia)
        }
    }

    func testSemTrechosEhSemTexto() async {
        let p = ProvedorFalso()
        do {
            _ = try await Resumidor.resumir([], provedor: p)
            XCTFail("esperava erro")
        } catch {
            XCTAssertEqual(error as? ErroIA, .semTexto)
        }
    }

    func testErroDoProvedorChegaAoChamador() async {
        let p = ProvedorFalso(orcamento: 10_000)
        p.erro = ErroIA.falhaRede("tempo esgotado")
        do {
            _ = try await Resumidor.resumir([Trecho(pagina: 1, texto: "x")], provedor: p)
            XCTFail("esperava erro")
        } catch {
            XCTAssertEqual(error as? ErroIA, .falhaRede("tempo esgotado"))
        }
    }

    func testLotesRespeitamOrcamento() {
        let lotes = Lotes.agrupar([3, 3, 3, 10, 1], tamanho: { $0 }, orcamento: 6)
        XCTAssertEqual(lotes, [[3, 3], [3], [10], [1]])
    }
}

final class EscolhaIATests: XCTestCase {
    func testAutomaticoPrefereAparelhoDepoisOllamaDepoisApi() {
        let tudo = DisponibilidadeIA(aparelho: true, ollama: true, apiConfigurada: true)
        XCTAssertEqual(EscolhaIA.escolher(modo: .automatico, disponibilidade: tudo), .aparelho)
        let semAparelho = DisponibilidadeIA(aparelho: false, ollama: true, apiConfigurada: true)
        XCTAssertEqual(EscolhaIA.escolher(modo: .automatico, disponibilidade: semAparelho), .ollama)
        let soApi = DisponibilidadeIA(apiConfigurada: true)
        XCTAssertEqual(EscolhaIA.escolher(modo: .automatico, disponibilidade: soApi), .apiUsuario)
    }

    func testNenhumDisponivelDaNil() {
        XCTAssertNil(EscolhaIA.escolher(modo: .automatico, disponibilidade: DisponibilidadeIA()))
    }

    func testModoFixoNaoCaiParaOutroProvedor() {
        let so = DisponibilidadeIA(aparelho: true)
        XCTAssertNil(EscolhaIA.escolher(modo: .ollama, disponibilidade: so))
        XCTAssertEqual(EscolhaIA.escolher(modo: .aparelho, disponibilidade: so), .aparelho)
    }

    func testApiExigeAutorizacaoSoUmaVez() {
        XCTAssertTrue(EscolhaIA.exigeAutorizacao(.apiUsuario, jaAutorizado: false))
        XCTAssertFalse(EscolhaIA.exigeAutorizacao(.apiUsuario, jaAutorizado: true))
        XCTAssertFalse(EscolhaIA.exigeAutorizacao(.aparelho, jaAutorizado: false))
        XCTAssertFalse(EscolhaIA.exigeAutorizacao(.ollama, jaAutorizado: false))
    }

    func testSoNuvemSaiDoMac() {
        XCTAssertEqual(TipoProvedorIA.allCases.filter(\.saiDoMac), [.openAI, .anthropic, .apiUsuario, .chatGPT, .claudeCode])
    }
}

final class FormatosIATests: XCTestCase {
    func testOllamaCorpoTemModeloMensagensEStream() throws {
        let dados = try FormatoOllama.corpo(modelo: "llama3", prompt: Prompt(sistema: "s", usuario: "u"), transmitir: false)
        let json = try JSONSerialization.jsonObject(with: dados) as! [String: Any]
        XCTAssertEqual(json["model"] as? String, "llama3")
        XCTAssertEqual(json["stream"] as? Bool, false)
        let mensagens = json["messages"] as! [[String: String]]
        XCTAssertEqual(mensagens, [["role": "system", "content": "s"], ["role": "user", "content": "u"]])
    }

    func testOllamaLinhaDeStream() throws {
        let linha = #"{"message":{"role":"assistant","content":"oi"},"done":false}"#
        let r = try FormatoOllama.interpretarLinha(Data(linha.utf8))
        XCTAssertEqual(r.texto, "oi")
        XCTAssertFalse(r.fim)
    }

    func testOllamaSoAceitaEsteMac() {
        XCTAssertEqual(FormatoOllama.url(base: "http://localhost:11434", caminho: "/api/chat")?.absoluteString,
                       "http://localhost:11434/api/chat")
        XCTAssertEqual(FormatoOllama.url(base: "http://127.0.0.1:11434/", caminho: "/api/tags")?.absoluteString,
                       "http://127.0.0.1:11434/api/tags")
        XCTAssertNil(FormatoOllama.url(base: "http://192.168.0.10:11434", caminho: "/api/chat"))
        XCTAssertNil(FormatoOllama.url(base: "https://localhost:11434", caminho: "/api/chat"))
    }

    func testOllamaErroNoCorpo() {
        let linha = #"{"error":"model not found"}"#
        XCTAssertThrowsError(try FormatoOllama.interpretarLinha(Data(linha.utf8)))
    }

    func testCompativelCorpoEResposta() throws {
        let dados = try FormatoCompativel.corpo(modelo: "m", prompt: Prompt(sistema: "s", usuario: "u"), transmitir: true)
        let json = try JSONSerialization.jsonObject(with: dados) as! [String: Any]
        XCTAssertEqual(json["stream"] as? Bool, true)
        let resposta = #"{"choices":[{"message":{"role":"assistant","content":"resposta (p. 2)"}}]}"#
        XCTAssertEqual(try FormatoCompativel.textoDaResposta(Data(resposta.utf8)), "resposta (p. 2)")
    }

    func testCompativelSSE() throws {
        let delta = try FormatoCompativel.interpretarLinhaSSE(#"data: {"choices":[{"delta":{"content":"ol"}}]}"#)
        XCTAssertEqual(delta?.texto, "ol")
        XCTAssertEqual(delta?.fim, false)
        let fim = try FormatoCompativel.interpretarLinhaSSE("data: [DONE]")
        XCTAssertEqual(fim?.fim, true)
        XCTAssertNil(try FormatoCompativel.interpretarLinhaSSE(": comentario"))
    }

    func testUrlSoHttpsOuLocal() {
        XCTAssertEqual(FormatoCompativel.urlChat(base: "https://api.exemplo.com/v1/")?.absoluteString,
                       "https://api.exemplo.com/v1/chat/completions")
        XCTAssertEqual(FormatoCompativel.urlChat(base: "http://localhost:8080/v1")?.absoluteString,
                       "http://localhost:8080/v1/chat/completions")
        XCTAssertEqual(FormatoCompativel.urlModels(base: "http://localhost:1234/v1")?.absoluteString,
                       "http://localhost:1234/v1/models")
        XCTAssertNil(FormatoCompativel.urlChat(base: "http://api.exemplo.com/v1"))
        XCTAssertNil(FormatoCompativel.urlChat(base: "ftp://x"))
        XCTAssertNil(FormatoCompativel.urlChat(base: "não é url"))
    }

    func testCompativelListaModelos() throws {
        let json = #"{"data":[{"id":"llama-3.2-3b"},{"id":"qwen2.5-7b"}]}"#
        let modelos = try FormatoCompativel.modelosDaResposta(Data(json.utf8))
        XCTAssertEqual(modelos, ["llama-3.2-3b", "qwen2.5-7b"])
    }

    func testAnthropicCorpoEResposta() throws {
        let dados = try FormatoAnthropic.corpo(modelo: "claude-3-5-sonnet-latest", prompt: Prompt(sistema: "s", usuario: "u"), transmitir: false)
        let json = try JSONSerialization.jsonObject(with: dados) as! [String: Any]
        XCTAssertEqual(json["model"] as? String, "claude-3-5-sonnet-latest")
        XCTAssertEqual(json["system"] as? String, "s")
        XCTAssertEqual(json["stream"] as? Bool, false)
        let resposta = #"{"content":[{"type":"text","text":"olá (p. 1)"}]}"#
        XCTAssertEqual(try FormatoAnthropic.textoDaResposta(Data(resposta.utf8)), "olá (p. 1)")
    }

    func testAnthropicSSE() throws {
        let delta = try FormatoAnthropic.interpretarLinhaSSE(#"data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"parte"}}"#)
        XCTAssertEqual(delta?.texto, "parte")
        XCTAssertEqual(delta?.fim, false)
        let fim = try FormatoAnthropic.interpretarLinhaSSE(#"data: {"type":"message_stop"}"#)
        XCTAssertEqual(fim?.fim, true)
        XCTAssertEqual(FormatoAnthropic.urlMessages()?.absoluteString, "https://api.anthropic.com/v1/messages")
    }
}

final class ProvedorFalsoTests: XCTestCase {
    func testTransmitirEntregaRespostaInteira() async throws {
        let p = ProvedorFalso(respostas: ["texto final"])
        var partes: [String] = []
        for try await parte in p.transmitir(Prompt(sistema: "s", usuario: "u")) {
            partes.append(parte)
        }
        XCTAssertEqual(partes, ["texto final"])
    }
}
