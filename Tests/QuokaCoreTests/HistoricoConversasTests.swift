import XCTest
@testable import QuokaCore

final class HistoricoConversasTests: XCTestCase {
    func testSalvarECarregarPorDocumento() {
        var h = HistoricoConversas()
        let msgs = [
            MensagemIA(papel: .usuario, texto: "Resumo?"),
            MensagemIA(papel: .assistente, texto: "Resumo pronto (p. 1)."),
        ]
        h.salvar(chave: "/doc/a.pdf", mensagens: msgs, protegidoPorSenha: false)
        XCTAssertEqual(h.contagem, 1)
        XCTAssertEqual(h.carregar(chave: "/doc/a.pdf", protegidoPorSenha: false), msgs)
        XCTAssertEqual(h.carregar(chave: "/doc/b.pdf", protegidoPorSenha: false), [])
    }

    func testPdfProtegidoPorSenhaNaoGuardaNemRestaura() {
        var h = HistoricoConversas()
        let msgs = [
            MensagemIA(papel: .usuario, texto: "Segredo?"),
            MensagemIA(papel: .assistente, texto: "Resposta."),
        ]
        h.salvar(chave: "/doc/segredo.pdf", mensagens: msgs, protegidoPorSenha: true)
        XCTAssertEqual(h.contagem, 0)
        XCTAssertEqual(h.carregar(chave: "/doc/segredo.pdf", protegidoPorSenha: true), [])

        h.salvar(chave: "/doc/segredo.pdf", mensagens: msgs, protegidoPorSenha: false)
        XCTAssertEqual(h.carregar(chave: "/doc/segredo.pdf", protegidoPorSenha: true), [])
    }

    func testFiltraErrosPendentesERespostasVazias() {
        let msgs = [
            MensagemIA(papel: .usuario, texto: "Pergunta boa"),
            MensagemIA(papel: .assistente, texto: "Resposta boa"),
            MensagemIA(papel: .usuario, texto: "Pergunta com erro"),
            MensagemIA(papel: .assistente, texto: "", erro: "Falhou"),
            MensagemIA(papel: .usuario, texto: "Pergunta vazia"),
            MensagemIA(papel: .assistente, texto: "   "),
            MensagemIA(papel: .usuario, texto: "Pergunta pendente"),
            MensagemIA(papel: .assistente, texto: "Parcial", pendente: true),
        ]
        let limpas = HistoricoConversas.filtrarParaGuardar(msgs)
        XCTAssertEqual(limpas.count, 2)
        XCTAssertEqual(limpas[0].texto, "Pergunta boa")
        XCTAssertEqual(limpas[1].texto, "Resposta boa")
    }

    func testRemoverEApagarTodas() {
        var h = HistoricoConversas()
        let msgs = [
            MensagemIA(papel: .usuario, texto: "P1"),
            MensagemIA(papel: .assistente, texto: "R1"),
        ]
        h.salvar(chave: "/a.pdf", mensagens: msgs, protegidoPorSenha: false)
        h.salvar(chave: "/b.pdf", mensagens: msgs, protegidoPorSenha: false)
        XCTAssertEqual(h.contagem, 2)

        h.remover(chave: "/a.pdf")
        XCTAssertEqual(h.contagem, 1)

        h.apagarTodas()
        XCTAssertEqual(h.contagem, 0)
    }

    func testCodificacaoIdaEVolta() throws {
        var h = HistoricoConversas()
        h.salvar(chave: "/a.pdf", mensagens: [
            MensagemIA(papel: .usuario, texto: "Oi"),
            MensagemIA(papel: .assistente, texto: "Olá"),
        ], protegidoPorSenha: false)
        let dados = try JSONEncoder().encode(h)
        let lido = try JSONDecoder().decode(HistoricoConversas.self, from: dados)
        XCTAssertEqual(lido, h)
    }
}
