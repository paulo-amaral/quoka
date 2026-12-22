import XCTest
@testable import QuokaCore

/// Entrar com o ChatGPT e Claude Code: as partes sem rede. Casos portados dos testes do Capy.
final class ContasIATests: XCTestCase {
    /// Valor esperado de `printf %s <verificador> | openssl dgst -sha256 -binary | base64`, em base64 de URL.
    func testDesafioPKCEEhSHA256EmBase64DeURL() {
        XCTAssertEqual(LoginChatGPT.desafio(para: "dBjftJeZ4CVP-mJ92IZd7xUu1d0Hs_e9fn4CgHQh8sQ"),
                       "SKTMNoSaU3tyesJRkcWu21CIzxO93WloptCNj47VneM")
    }

    func testPrimeiroLoginRegistraOQuokaOsSeguintesReusamOCliente() throws {
        let primeiro = LoginChatGPT.PedidoAutorizacao(idHost: "urn:uuid:x", clienteEmitido: nil,
                                                      enderecoRetorno: "http://127.0.0.1:5000/auth/callback")
        let itens = try XCTUnwrap(URLComponents(url: primeiro.url, resolvingAgainstBaseURL: false)?.queryItems)
        let consulta = Dictionary(itens.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
        XCTAssertEqual(primeiro.url.host, "auth.openai.com")
        XCTAssertEqual(consulta["client_id"], "dynamic_agent_client")
        XCTAssertEqual(consulta["agent_name_hint"], "Quoka")
        XCTAssertEqual(consulta["code_challenge_method"], "S256")
        XCTAssertEqual(consulta["code_challenge"], LoginChatGPT.desafio(para: primeiro.verificador))
        XCTAssertEqual(consulta["resource"], "https://api.openai.com/v1")
        XCTAssertTrue(consulta["scope"]?.contains("chatgpt.tokens.use.direct") == true)

        let depois = LoginChatGPT.PedidoAutorizacao(idHost: "urn:uuid:x", clienteEmitido: "oaiapp_1",
                                                    enderecoRetorno: "http://127.0.0.1:5000/auth/callback")
        XCTAssertTrue(depois.url.absoluteString.contains("client_id=oaiapp_1"))
        XCTAssertFalse(depois.url.absoluteString.contains("agent_name_hint"))
    }

    func testRetornoEhConferidoContraOPedido() throws {
        let pedido = LoginChatGPT.PedidoAutorizacao(idHost: "h", clienteEmitido: nil, enderecoRetorno: "http://127.0.0.1:1/auth/callback")
        XCTAssertEqual(try pedido.validar(retorno: ["state": pedido.estado, "code": "c", "client_id": "oaiapp_9"]), "oaiapp_9")
        XCTAssertThrowsError(try pedido.validar(retorno: ["state": "outro", "code": "c", "client_id": "oaiapp_9"])) {
            XCTAssertEqual($0 as? LoginChatGPT.Erro, .estadoDiferente)
        }
        XCTAssertThrowsError(try pedido.validar(retorno: ["state": pedido.estado, "error": "access_denied"])) {
            XCTAssertEqual($0 as? LoginChatGPT.Erro, .negado)
        }
    }

    func testConsultaDoRetornoLeSoOCaminhoDoLogin() {
        XCTAssertEqual(LoginChatGPT.consultaRetorno(linhaPedido: "GET /auth/callback?code=a%2Bb&state=s HTTP/1.1"), ["code": "a+b", "state": "s"])
        XCTAssertNil(LoginChatGPT.consultaRetorno(linhaPedido: "GET /favicon.ico HTTP/1.1"))
        XCTAssertNil(LoginChatGPT.consultaRetorno(linhaPedido: "POST /auth/callback?code=a HTTP/1.1"))
    }

    func testIdTokenEhLidoEConferido() throws {
        let carga = LoginChatGPT.base64URL(Data(#"{"email":"user@example.com","nonce":"n","iss":"https://auth.openai.com","aud":["oaiapp_1"]}"#.utf8))
        let declaracoes = try XCTUnwrap(LoginChatGPT.declaracoes(idToken: "e30.\(carga).sig"))
        XCTAssertEqual(declaracoes["email"] as? String, "user@example.com")
        XCTAssertTrue(LoginChatGPT.idTokenConfere(declaracoes, cliente: "oaiapp_1", nonce: "n"))
        XCTAssertFalse(LoginChatGPT.idTokenConfere(declaracoes, cliente: "oaiapp_1", nonce: "outro"))
        XCTAssertFalse(LoginChatGPT.idTokenConfere(declaracoes, cliente: "oaiapp_2", nonce: "n"))
        XCTAssertNil(LoginChatGPT.declaracoes(idToken: "nao-e-jwt"))
    }

    func testCorpoDoFormularioCodificaCaracteresReservados() {
        XCTAssertEqual(String(decoding: LoginChatGPT.corpoFormulario(["b": "x y", "a": "1+2&3"]), as: UTF8.self), "a=1%2B2%263&b=x%20y")
    }

    func testCorpoDaRespostaNaoGuardaETransmite() throws {
        let dados = try FormatoChatGPT.corpo(modelo: "gpt-x", prompt: Prompt(sistema: "regras", usuario: "pergunta"))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: dados) as? [String: Any])
        XCTAssertEqual(json["store"] as? Bool, false)
        XCTAssertEqual(json["stream"] as? Bool, true)
        XCTAssertEqual(json["instructions"] as? String, "regras")
        XCTAssertNil(json["temperature"])
    }

    func testFluxoJuntaOTextoAteConcluir() throws {
        XCTAssertNil(try FormatoChatGPT.interpretarLinhaSSE("event: response.output_text.delta"))
        let a = try XCTUnwrap(FormatoChatGPT.interpretarLinhaSSE(#"data: {"type":"response.output_text.delta","delta":"Olá, "}"#))
        let b = try XCTUnwrap(FormatoChatGPT.interpretarLinhaSSE(#"data: {"type":"response.output_text.delta","delta":"mundo"}"#))
        XCTAssertEqual(a.texto + b.texto, "Olá, mundo")
        XCTAssertFalse(b.fim)
        XCTAssertEqual(try FormatoChatGPT.interpretarLinhaSSE(#"data: {"type":"response.completed","response":{}}"#)?.fim, true)
    }

    func testFluxoExplicaOLimiteDoPlano() {
        XCTAssertThrowsError(try FormatoChatGPT.interpretarLinhaSSE(
            #"data: {"type":"response.failed","response":{"error":{"code":"subscription_sharing_usage_limit_exceeded"}}}"#)) {
            XCTAssertTrue(($0 as? ErroIA)?.mensagem.contains("limite de uso") == true)
        }
    }

    func testModelosVisiveisDaConta() throws {
        let dados = Data(#"{"models":[{"slug":"gpt-a","visibility":"list"},{"slug":"gpt-oculto","visibility":"hide"},{"id":"gpt-b"}]}"#.utf8)
        XCTAssertEqual(try FormatoChatGPT.modelosDaResposta(dados), ["gpt-a", "gpt-b"])
    }

    func testEstadoDoClaudeCode() {
        XCTAssertEqual(StatusClaudeCode.ler(Data(#"{"loggedIn":true,"authMethod":"claude.ai","subscriptionType":"pro"}"#.utf8)),
                       StatusClaudeCode.Estado(entrou: true, assinatura: "pro"))
        XCTAssertEqual(StatusClaudeCode.ler(Data(#"{"loggedIn":false}"#.utf8)), StatusClaudeCode.Estado(entrou: false, assinatura: nil))
        XCTAssertNil(StatusClaudeCode.ler(Data("Not logged in".utf8)))
    }

    func testAssinaturasEntramNaEscolhaEMarcamSaidaDoMac() {
        XCTAssertTrue(TipoProvedorIA.chatGPT.saiDoMac)
        XCTAssertTrue(TipoProvedorIA.claudeCode.saiDoMac)
        XCTAssertEqual(EscolhaIA.escolher(modo: .chatGPT, disponibilidade: DisponibilidadeIA(chatGPT: true)), .chatGPT)
        XCTAssertNil(EscolhaIA.escolher(modo: .claudeCode, disponibilidade: DisponibilidadeIA(chatGPT: true)))
        XCTAssertEqual(EscolhaIA.escolher(modo: .automatico, disponibilidade: DisponibilidadeIA(claudeCode: true)), .claudeCode)
    }
}
