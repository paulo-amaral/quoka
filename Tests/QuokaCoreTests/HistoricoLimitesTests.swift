import XCTest
@testable import QuokaCore

final class HistoricoLimitesTests: XCTestCase {
    private func par(_ n: Int) -> [MensagemIA] {
        [MensagemIA(papel: .usuario, texto: "p\(n)"), MensagemIA(papel: .assistente, texto: "r\(n)")]
    }

    func testDescartaDocumentosMaisAntigos() {
        var h = HistoricoConversas()
        for i in 0...HistoricoConversas.maxDocumentos { h.salvar(chave: "d\(i)", mensagens: par(i), protegidoPorSenha: false) }
        XCTAssertEqual(h.contagem, HistoricoConversas.maxDocumentos)
        XCTAssertTrue(h.carregar(chave: "d0", protegidoPorSenha: false).isEmpty)
        XCTAssertFalse(h.carregar(chave: "d\(HistoricoConversas.maxDocumentos)", protegidoPorSenha: false).isEmpty)
    }

    func testLimitaMensagensPorDocumento() {
        var h = HistoricoConversas()
        let muitas = (0..<50).flatMap(par)
        h.salvar(chave: "d", mensagens: muitas, protegidoPorSenha: false)
        XCTAssertEqual(h.carregar(chave: "d", protegidoPorSenha: false).count, HistoricoConversas.maxMensagensPorDocumento)
    }
}
