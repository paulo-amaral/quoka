import AppKit
import CoreText
import PDFKit
import QuokaCore

/// Monta a página com a camada de texto invisível do OCR.
/// A página nova desenha só o conteúdo da original (sem anotações, que são movidas à parte) e depois o texto em modo invisível.
enum CamadaTexto {
    /// Tamanho da página como aparece na tela (girada). É a imagem que o OCR lê.
    static func tamanhoNaTela(de pagina: PDFPage) -> CGSize {
        let midia = pagina.bounds(for: .mediaBox).size
        return girada(pagina) ? CGSize(width: midia.height, height: midia.width) : midia
    }

    /// Página nova com o conteúdo original e o texto do OCR. Devolve nil se a montagem falhar; a original não é tocada nesse caso.
    static func paginaComTexto(substituindo original: PDFPage, linhas: [LinhaOCR]) -> PDFPage? {
        var caixa = original.bounds(for: .mediaBox)
        guard caixa.width > 0, caixa.height > 0, let referencia = original.pageRef else { return nil }

        let dados = NSMutableData()
        guard let consumidor = CGDataConsumer(data: dados as CFMutableData),
              let ctx = CGContext(consumer: consumidor, mediaBox: &caixa, nil) else { return nil }
        ctx.beginPDFPage(nil)
        ctx.drawPDFPage(referencia)
        ctx.setTextDrawingMode(.invisible)
        for linha in linhas where OCR.temTexto(linha.texto) {
            desenhar(linha, na: caixa, no: ctx, rotacao: original.rotation)
        }
        ctx.endPDFPage()
        ctx.closePDF()

        guard let doc = PDFDocument(data: dados as Data), let nova = doc.page(at: 0) else { return nil }
        nova.rotation = original.rotation
        for anotacao in original.annotations {
            original.removeAnnotation(anotacao)
            nova.addAnnotation(anotacao)
        }
        return nova
    }

    // MARK: Desenho

    private static let fonteBase: CGFloat = 10

    /// Desenha uma linha em modo invisível, com a largura ajustada à caixa reconhecida.
    private static func desenhar(_ linha: LinhaOCR, na midia: CGRect, no ctx: CGContext, rotacao: Int) {
        let r = caixaNaMidia(linha, midia: midia, rotacao: rotacao)
        let giro = normalizada(rotacao)
        // Na página girada, a linha corre ao longo da altura da caixa na mídia.
        let comprimento = (giro == 90 || giro == 270) ? r.height : r.width
        let medida = largura(de: linha.texto, tamanho: fonteBase)
        let tamanho = OCR.tamanhoFonte(larguraAlvo: comprimento, larguraMedida: medida, tamanhoBase: Double(fonteBase))
        let fonte = CTFontCreateWithName("Helvetica" as CFString, CGFloat(tamanho), nil)
        let atributos = [NSAttributedString.Key(kCTFontAttributeName as String): fonte]
        let texto = CTLineCreateWithAttributedString(NSAttributedString(string: linha.texto, attributes: atributos))
        // Origem da linha de base e direção do texto, para que ele fique alinhado ao que aparece na tela.
        let (origem, angulo): (CGPoint, CGFloat) = {
            switch giro {
            case 90: return (CGPoint(x: r.maxX, y: r.minY), .pi / 2)
            case 180: return (CGPoint(x: r.maxX, y: r.maxY), .pi)
            case 270: return (CGPoint(x: r.minX, y: r.maxY), -.pi / 2)
            default: return (CGPoint(x: r.minX, y: r.minY), 0)
            }
        }()
        ctx.saveGState()
        ctx.translateBy(x: origem.x, y: origem.y)
        ctx.rotate(by: angulo)
        ctx.textPosition = .zero
        CTLineDraw(texto, ctx)
        ctx.restoreGState()
    }

    private static func largura(de texto: String, tamanho: CGFloat) -> Double {
        let fonte = CTFontCreateWithName("Helvetica" as CFString, tamanho, nil)
        let linha = CTLineCreateWithAttributedString(
            NSAttributedString(string: texto, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): fonte])
        )
        return CTLineGetTypographicBounds(linha, nil, nil, nil)
    }

    /// Caixa da linha (tela, girada, origem em cima à esquerda) convertida para a mídia (origem em baixo à esquerda).
    static func caixaNaMidia(_ linha: LinhaOCR, midia: CGRect, rotacao: Int) -> CGRect {
        caixaNaMidia(x: linha.x, y: linha.y, largura: linha.largura, altura: linha.altura, midia: midia, rotacao: rotacao)
    }

    /// Qualquer caixa normalizada da tela (girada, origem em cima à esquerda) convertida para a mídia (origem em baixo à esquerda).
    static func caixaNaMidia(x: Double, y: Double, largura: Double, altura: Double, midia: CGRect, rotacao: Int) -> CGRect {
        let tela = tamanhoNaTela(largura: midia.width, altura: midia.height, rotacao: rotacao)
        let canto1 = mapearParaMidia(x: x * tela.width, y: y * tela.height, mediaW: midia.width, mediaH: midia.height, rotacao: rotacao)
        let canto2 = mapearParaMidia(
            x: (x + largura) * tela.width,
            y: (y + altura) * tela.height,
            mediaW: midia.width, mediaH: midia.height, rotacao: rotacao
        )
        let x0 = min(canto1.x, canto2.x), x1 = max(canto1.x, canto2.x)
        let y0 = min(canto1.y, canto2.y), y1 = max(canto1.y, canto2.y)
        // Os cantos já estão em origem em cima. CoreGraphics usa origem em baixo, então y sobe a partir do fundo da mídia.
        return CGRect(x: midia.minX + x0, y: midia.minY + midia.height - y1, width: x1 - x0, height: y1 - y0)
    }

    /// O caminho inverso de `caixaNaMidia`: retângulo da mídia (origem em baixo) para caixa normalizada da tela.
    static func caixaNaTela(_ r: CGRect, midia: CGRect, rotacao: Int) -> RetanguloDetectado {
        let tela = tamanhoNaTela(largura: midia.width, altura: midia.height, rotacao: rotacao)
        // Cantos na mídia com origem em cima, depois girados para a tela.
        let cantos = [
            CGPoint(x: r.minX - midia.minX, y: midia.height - (r.maxY - midia.minY)),
            CGPoint(x: r.maxX - midia.minX, y: midia.height - (r.minY - midia.minY)),
        ].map { p -> CGPoint in
            switch normalizada(rotacao) {
            case 90: return CGPoint(x: midia.height - p.y, y: p.x)
            case 180: return CGPoint(x: midia.width - p.x, y: midia.height - p.y)
            case 270: return CGPoint(x: p.y, y: midia.width - p.x)
            default: return p
            }
        }
        let x0 = min(cantos[0].x, cantos[1].x), x1 = max(cantos[0].x, cantos[1].x)
        let y0 = min(cantos[0].y, cantos[1].y), y1 = max(cantos[0].y, cantos[1].y)
        return RetanguloDetectado(x: x0 / tela.width, y: y0 / tela.height,
                                  largura: (x1 - x0) / tela.width, altura: (y1 - y0) / tela.height)
    }

    /// Ponto na tela (girada, origem em cima à esquerda) para o ponto correspondente na mídia (origem em cima à esquerda).
    /// /Rotate é a rotação em sentido horário, como o PDFKit mostra a página.
    static func mapearParaMidia(x: CGFloat, y: CGFloat, mediaW: CGFloat, mediaH: CGFloat, rotacao: Int) -> CGPoint {
        switch normalizada(rotacao) {
        case 90: return CGPoint(x: y, y: mediaH - x)
        case 180: return CGPoint(x: mediaW - x, y: mediaH - y)
        case 270: return CGPoint(x: mediaW - y, y: x)
        default: return CGPoint(x: x, y: y)
        }
    }

    private static func tamanhoNaTela(largura: CGFloat, altura: CGFloat, rotacao: Int) -> CGSize {
        girada(rotacao) ? CGSize(width: altura, height: largura) : CGSize(width: largura, height: altura)
    }

    private static func girada(_ pagina: PDFPage) -> Bool { girada(pagina.rotation) }
    private static func girada(_ rotacao: Int) -> Bool { normalizada(rotacao) == 90 || normalizada(rotacao) == 270 }

    private static func normalizada(_ rotacao: Int) -> Int { ((rotacao % 360) + 360) % 360 }
}
