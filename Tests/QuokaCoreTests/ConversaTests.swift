import XCTest
@testable import QuokaCore

final class ConversaTests: XCTestCase {
    func testPerguntaVaziaNaoEntra() {
        var c = Conversa()
        XCTAssertNil(c.enviarPergunta("   \n"))
        XCTAssertTrue(c.vazia)
    }

    func testPerguntaECRespostaPendente() {
        var c = Conversa()
        c.enviarPergunta(" qual o prazo? ")
        XCTAssertEqual(c.mensagens.count, 2)
        XCTAssertEqual(c.mensagens[0].texto, "qual o prazo?")
        XCTAssertEqual(c.mensagens[0].papel, .usuario)
        XCTAssertTrue(c.mensagens[1].pendente)
        XCTAssertTrue(c.ocupada)
    }

    func testAcrescentarEConcluir() {
        var c = Conversa()
        c.enviarPergunta("a")
        c.acrescentar("Parte 1 ")
        c.acrescentar("(p. 3).")
        c.concluir()
        XCTAssertEqual(c.mensagens[1].texto, "Parte 1 (p. 3).")
        XCTAssertFalse(c.ocupada)
        XCTAssertEqual(c.ultimaResposta, "Parte 1 (p. 3).")
    }

    func testRespostaVaziaSomeAoConcluir() {
        var c = Conversa()
        c.enviarPergunta("a")
        c.concluir()
        XCTAssertEqual(c.mensagens.count, 1)
        XCTAssertNil(c.ultimaResposta)
    }

    func testPararMantemParcial() {
        var c = Conversa()
        c.enviarPergunta("a")
        c.acrescentar("meio")
        c.parar()
        XCTAssertEqual(c.mensagens.last?.texto, "meio")
        XCTAssertFalse(c.ocupada)
    }

    func testFalhaFicaNaBolhaSemResposta() {
        var c = Conversa()
        c.enviarPergunta("a")
        c.falhar("Configure um provedor.")
        XCTAssertEqual(c.mensagens.count, 2)
        XCTAssertEqual(c.mensagens[1].erro, "Configure um provedor.")
        XCTAssertNil(c.ultimaResposta)
        XCTAssertFalse(c.ocupada)
    }

    func testDefinirRespostaESemPendenteNaoAltera() {
        var c = Conversa()
        c.enviarPergunta("a")
        c.definirResposta("Resumo")
        c.concluir()
        c.acrescentar("ignorado")
        XCTAssertEqual(c.ultimaResposta, "Resumo")
    }

    func testLimpar() {
        var c = Conversa()
        c.enviarPergunta("a")
        c.limpar()
        XCTAssertTrue(c.vazia)
    }
}
