import XCTest
@testable import QuokaCore

final class AssinaturasTests: XCTestCase {
    private func nova(_ n: Int) -> Assinatura {
        Assinatura(id: UUID(uuidString: "00000000-0000-0000-0000-00000000000\(n)")!, arquivo: "\(n).png")
    }

    func testAceitaAteTres() throws {
        var lista = ListaAssinaturas()
        try lista.adicionar(nova(1))
        try lista.adicionar(nova(2))
        try lista.adicionar(nova(3))
        XCTAssertTrue(lista.cheia)
        XCTAssertEqual(lista.quantidade, 3)
    }

    func testQuartaEhRecusada() throws {
        var lista = ListaAssinaturas()
        for n in 1...3 { try lista.adicionar(nova(n)) }
        XCTAssertThrowsError(try lista.adicionar(nova(4))) { erro in
            XCTAssertEqual(erro as? ListaAssinaturas.Erro, .limiteAtingido)
        }
        XCTAssertEqual(lista.quantidade, 3)
    }

    func testInicializadorCortaEmTres() {
        let lista = ListaAssinaturas(itens: (1...5).map(nova))
        XCTAssertEqual(lista.itens.map(\.arquivo), ["1.png", "2.png", "3.png"])
    }

    func testOrdemDeInsercao() throws {
        var lista = ListaAssinaturas()
        try lista.adicionar(nova(1))
        try lista.adicionar(nova(2))
        XCTAssertEqual(lista.itens.map(\.arquivo), ["1.png", "2.png"])
    }

    func testRemoverDevolveItemEMantemOrdem() throws {
        var lista = ListaAssinaturas()
        for n in 1...3 { try lista.adicionar(nova(n)) }
        let removida = try lista.remover(id: nova(2).id)
        XCTAssertEqual(removida.arquivo, "2.png")
        XCTAssertEqual(lista.itens.map(\.arquivo), ["1.png", "3.png"])
        XCTAssertFalse(lista.cheia)
    }

    func testRemoverInexistenteFalha() {
        var lista = ListaAssinaturas()
        XCTAssertThrowsError(try lista.remover(id: UUID())) { erro in
            XCTAssertEqual(erro as? ListaAssinaturas.Erro, .naoEncontrada)
        }
    }

    func testMoverReordena() throws {
        var lista = ListaAssinaturas()
        for n in 1...3 { try lista.adicionar(nova(n)) }
        try lista.mover(id: nova(3).id, para: 0)
        XCTAssertEqual(lista.itens.map(\.arquivo), ["3.png", "1.png", "2.png"])
        try lista.mover(id: nova(3).id, para: 99)
        XCTAssertEqual(lista.itens.map(\.arquivo), ["1.png", "2.png", "3.png"])
    }

    func testCodificacaoIdaEVolta() throws {
        var lista = ListaAssinaturas()
        try lista.adicionar(nova(1))
        let dados = try JSONEncoder().encode(lista)
        let lido = try JSONDecoder().decode(ListaAssinaturas.self, from: dados)
        XCTAssertEqual(lido, lista)
    }
}
