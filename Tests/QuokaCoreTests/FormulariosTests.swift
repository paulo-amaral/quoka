import XCTest
@testable import QuokaCore

/// Página A4 em pontos (595 × 842). As caixas dos testes são normalizadas, origem em cima à esquerda.
final class FormulariosTests: XCTestCase {
    private let largura = 595.0
    private let altura = 842.0

    private func detectar(_ linhas: [LinhaOCR], _ retangulos: [RetanguloDetectado] = [],
                          existentes: [RetanguloDetectado] = []) -> [CampoDetectado] {
        Formularios.detectarCampos(linhas: linhas, retangulos: retangulos, existentes: existentes,
                                   larguraPagina: largura, alturaPagina: altura)
    }

    func testSublinhadoViraCampoDeTextoComNomeDoRotulo() {
        // "Nome: " ocupa 6 de 20 caracteres; os 14 sublinhados ficam no resto da linha.
        let campos = detectar([LinhaOCR(texto: "Nome: ______________", x: 0.1, y: 0.2, largura: 0.4, altura: 0.02)])
        XCTAssertEqual(campos.count, 1)
        XCTAssertEqual(campos[0].tipo, .texto)
        XCTAssertEqual(campos[0].nome, "Nome")
        XCTAssertEqual(campos[0].x, 0.1 + 0.4 * 6 / 20, accuracy: 0.001)
        XCTAssertEqual(campos[0].largura, 0.4 * 14 / 20, accuracy: 0.001)
    }

    func testLinhaSoDeSublinhadosUsaORotuloAEsquerda() {
        let campos = detectar([
            LinhaOCR(texto: "Endereço", x: 0.1, y: 0.3, largura: 0.12, altura: 0.02),
            LinhaOCR(texto: "______________", x: 0.25, y: 0.3, largura: 0.5, altura: 0.02),
        ])
        XCTAssertEqual(campos.map(\.nome), ["Endereço"])
    }

    func testRotuloComDoisPontosEEspacoVazioViraCampoAteAMargem() {
        let campos = detectar([LinhaOCR(texto: "Telefone:", x: 0.1, y: 0.4, largura: 0.12, altura: 0.02)])
        XCTAssertEqual(campos.count, 1)
        XCTAssertEqual(campos[0].nome, "Telefone")
        XCTAssertGreaterThan(campos[0].x, 0.22)
        XCTAssertEqual(campos[0].x + campos[0].largura, Formularios.margemDireita, accuracy: 0.001)
    }

    func testCampoDoRotuloTerminaAntesDoProximoRotuloNaMesmaLinha() {
        let campos = detectar([
            LinhaOCR(texto: "Cidade:", x: 0.1, y: 0.5, largura: 0.1, altura: 0.02),
            LinhaOCR(texto: "CEP:", x: 0.6, y: 0.5, largura: 0.06, altura: 0.02),
        ])
        XCTAssertEqual(campos.map(\.nome), ["Cidade", "CEP"])
        XCTAssertLessThan(campos[0].x + campos[0].largura, 0.6)
    }

    func testRotuloJaPreenchidoNaoViraCampo() {
        let campos = detectar([
            LinhaOCR(texto: "Data:", x: 0.1, y: 0.6, largura: 0.07, altura: 0.02),
            LinhaOCR(texto: "12/03/2026", x: 0.19, y: 0.6, largura: 0.15, altura: 0.02),
        ])
        XCTAssertTrue(campos.isEmpty)
    }

    func testSimboloDeCaixaViraCaixaDeSelecao() {
        let campos = detectar([LinhaOCR(texto: "☐ Aceito os termos", x: 0.1, y: 0.7, largura: 0.3, altura: 0.02)])
        XCTAssertEqual(campos.count, 1)
        XCTAssertEqual(campos[0].tipo, .caixaSelecao)
        XCTAssertEqual(campos[0].nome, "Aceito os termos")
        // Quadrada em pontos: lado igual à altura da linha.
        XCTAssertEqual(campos[0].largura * largura, campos[0].altura * altura, accuracy: 0.5)
    }

    func testQuadradoPequenoViraCaixaComONomeDoTextoADireita() {
        // 12 × 12 pt.
        let quadrado = RetanguloDetectado(x: 0.1, y: 0.75, largura: 12 / largura, altura: 12 / altura)
        let campos = detectar([LinhaOCR(texto: "Sim", x: 0.13, y: 0.75, largura: 0.05, altura: 0.015)], [quadrado])
        XCTAssertEqual(campos.map(\.tipo), [.caixaSelecao])
        XCTAssertEqual(campos.map(\.nome), ["Sim"])
    }

    func testRetanguloLargoVazioViraCampoDeTexto() {
        // 300 × 20 pt, com rótulo à esquerda na mesma linha.
        let caixa = RetanguloDetectado(x: 0.3, y: 0.8, largura: 300 / largura, altura: 20 / altura)
        let campos = detectar([LinhaOCR(texto: "E-mail", x: 0.1, y: 0.802, largura: 0.1, altura: 0.018)], [caixa])
        XCTAssertEqual(campos.map(\.tipo), [.texto])
        XCTAssertEqual(campos.map(\.nome), ["E-mail"])
    }

    func testRetanguloComTextoDentroNaoViraCampo() {
        let caixa = RetanguloDetectado(x: 0.1, y: 0.85, largura: 300 / largura, altura: 20 / altura)
        let campos = detectar([LinhaOCR(texto: "Total geral", x: 0.12, y: 0.853, largura: 0.2, altura: 0.015)], [caixa])
        XCTAssertTrue(campos.isEmpty)
    }

    // Casos vistos no Vision real (VNDetectContoursRequest sobre um formulário gerado).

    func testLinhaHorizontalViraCampoAcimaComORotuloAEsquerda() {
        // O Vision lê "Nome: ______" como "Nome: _"; o sublinhado aparece como contorno de 262 × 1 pt.
        let linha = RetanguloDetectado(x: 100 / largura, y: 129 / altura, largura: 262 / largura, altura: 1 / altura)
        let campos = detectar([LinhaOCR(texto: "Nome: _", x: 59 / largura, y: 117 / altura, largura: 48 / largura, altura: 16 / altura)], [linha])
        XCTAssertEqual(campos.map(\.tipo), [.texto])
        XCTAssertEqual(campos.map(\.nome), ["Nome"])
        XCTAssertEqual(campos[0].x, linha.x, accuracy: 0.001)
        XCTAssertEqual(campos[0].y + campos[0].altura, linha.y, accuracy: 0.001)
    }

    func testLinhaQueAtravessaAPaginaEhSeparadorNaoCampo() {
        let separador = RetanguloDetectado(x: 0.05, y: 0.5, largura: 0.9, altura: 1 / altura)
        XCTAssertTrue(detectar([], [separador]).isEmpty)
    }

    func testTituloSublinhadoNaoViraCampo() {
        let sublinhado = RetanguloDetectado(x: 0.1, y: 0.2 + 20 / altura, largura: 0.3, altura: 1 / altura)
        let titulo = LinhaOCR(texto: "Dados pessoais", x: 0.1, y: 0.2, largura: 0.3, altura: 18 / altura)
        XCTAssertTrue(detectar([titulo], [sublinhado]).isEmpty)
    }

    func testContornoDeLetraDentroDoTextoNaoViraCaixa() {
        // Um "O" de 9 × 11 pt dentro de uma linha de 16 pt.
        let letra = RetanguloDetectado(x: 0.2, y: 0.3 + 2 / altura, largura: 9 / largura, altura: 11 / altura)
        let linha = LinhaOCR(texto: "Observações", x: 0.19, y: 0.3, largura: 0.2, altura: 16 / altura)
        XCTAssertTrue(detectar([linha], [letra]).isEmpty)
    }

    func testCaixaQueOVisionLeuComoTextoViraCaixaComNomeLimpo() {
        // O quadrado de 13 pt entra no texto como "_ Aceito os termos" (linha de 11 pt).
        let quadrado = RetanguloDetectado(x: 60 / largura, y: 339 / altura, largura: 13 / largura, altura: 13 / altura)
        let linhas = [
            LinhaOCR(texto: "_ Aceito os termos", x: 59 / largura, y: 341 / altura, largura: 118 / largura, altura: 11 / altura),
            LinhaOCR(texto: "- Quero receber novidades", x: 60 / largura, y: 371 / altura, largura: 164 / largura, altura: 12 / altura),
        ]
        let outro = RetanguloDetectado(x: 60 / largura, y: 369 / altura, largura: 13 / largura, altura: 13 / altura)
        // Contorno do "A" de "Aceito": passa 1 pt acima da caixa de texto, que o Vision corta justa.
        let letra = RetanguloDetectado(x: 80 / largura, y: 340 / altura, largura: 7 / largura, altura: 9 / altura)
        let campos = detectar(linhas, [quadrado, outro, letra])
        XCTAssertEqual(campos.map(\.tipo), [.caixaSelecao, .caixaSelecao])
        XCTAssertEqual(campos.map(\.nome), ["Aceito os termos", "Quero receber novidades"])
    }

    func testCampoSobreCampoQueJaExisteEhDescartado() {
        let existente = RetanguloDetectado(x: 0.2, y: 0.395, largura: 0.7, altura: 0.03)
        let campos = detectar([LinhaOCR(texto: "Telefone:", x: 0.1, y: 0.4, largura: 0.12, altura: 0.02)],
                              existentes: [existente])
        XCTAssertTrue(campos.isEmpty)
    }

    func testDuasRegrasNoMesmoLugarDaoUmCampoSo() {
        let caixa = RetanguloDetectado(x: 0.24, y: 0.395, largura: 0.7, altura: 0.03)
        let campos = detectar([LinhaOCR(texto: "Telefone:", x: 0.1, y: 0.4, largura: 0.12, altura: 0.02)], [caixa])
        XCTAssertEqual(campos.count, 1)
    }

    func testNomesRepetidosGanhamNumero() {
        let campos = detectar([
            LinhaOCR(texto: "Nome:", x: 0.1, y: 0.1, largura: 0.08, altura: 0.02),
            LinhaOCR(texto: "Nome:", x: 0.1, y: 0.2, largura: 0.08, altura: 0.02),
        ])
        XCTAssertEqual(campos.map(\.nome), ["Nome", "Nome 2"])
    }

    func testCamposSaemEmOrdemDeLeitura() {
        let campos = detectar([
            LinhaOCR(texto: "Segundo:", x: 0.1, y: 0.5, largura: 0.1, altura: 0.02),
            LinhaOCR(texto: "Primeiro:", x: 0.1, y: 0.1, largura: 0.1, altura: 0.02),
        ])
        XCTAssertEqual(campos.map(\.nome), ["Primeiro", "Segundo"])
    }
}
