import XCTest
@testable import QuokaCore

final class MarcadoresEExportacaoTests: XCTestCase {
    func testAlternarEManterOrdenado() {
        var m = MarcadoresPagina()
        m.alternar(caminho: "/a.pdf", pagina: 5)
        m.alternar(caminho: "/a.pdf", pagina: 1)
        m.alternar(caminho: "/a.pdf", pagina: 3)
        XCTAssertTrue(m.estaMarcada(caminho: "/a.pdf", pagina: 1))
        XCTAssertEqual(m.paginasMarcadas(caminho: "/a.pdf"), [1, 3, 5])

        m.alternar(caminho: "/a.pdf", pagina: 3)
        XCTAssertFalse(m.estaMarcada(caminho: "/a.pdf", pagina: 3))
        XCTAssertEqual(m.paginasMarcadas(caminho: "/a.pdf"), [1, 5])
    }

    func testCodificacaoIdaEVoltaMarcadores() throws {
        var m = MarcadoresPagina()
        m.alternar(caminho: "/a.pdf", pagina: 2)
        let dados = try JSONEncoder().encode(m)
        let lido = try JSONDecoder().decode(MarcadoresPagina.self, from: dados)
        XCTAssertEqual(lido, m)
    }

    func testExportarMarkdownVazio() {
        XCTAssertEqual(ExportacaoNotas.markdown(anotacoes: [], marcadas: []), "")
    }

    func testExportarMarkdownComNotasEMarcadas() {
        let r = Retangulo(x: 0.1, y: 0.5, largura: 0.2, altura: 0.05)
        let notas = [
            Anotacao(tipo: .nota, pagina: 2, texto: "Rever cláusula", retangulo: r),
            Anotacao(tipo: .destaque, pagina: 0, texto: "Prazo de 30 dias", retangulo: r),
        ]
        let md = ExportacaoNotas.markdown(anotacoes: notas, marcadas: [4, 0])
        XCTAssertTrue(md.contains("## Notas"))
        XCTAssertTrue(md.contains("- **Página 1** (Destaque): Prazo de 30 dias"))
        XCTAssertTrue(md.contains("- **Página 3** (Nota): Rever cláusula"))
        XCTAssertTrue(md.contains("## Páginas marcadas"))
        XCTAssertTrue(md.contains("- Página 1"))
        XCTAssertTrue(md.contains("- Página 5"))
    }
}
