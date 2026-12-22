import AppKit
import CoreText
import PDFKit
import QuokaCore

/// Monta uma página nova: desenha a original e, por cima, o conteúdo pedido. As anotações da original são movidas.
/// Usado pelo OCR (texto invisível) e por Marcar (números, marca d'água, cabeçalho). Nada sai do Mac.
enum PaginaMarcada {
    /// Devolve nil se a montagem falhar; a original não é tocada nesse caso.
    static func montar(substituindo original: PDFPage, desenhar: (CGContext, CGRect, Int) -> Void) -> PDFPage? {
        var caixa = original.bounds(for: .mediaBox)
        guard caixa.width > 0, caixa.height > 0, let referencia = original.pageRef else { return nil }

        let dados = NSMutableData()
        guard let consumidor = CGDataConsumer(data: dados as CFMutableData),
              let ctx = CGContext(consumer: consumidor, mediaBox: &caixa, nil) else { return nil }
        ctx.beginPDFPage(nil)
        ctx.drawPDFPage(referencia)
        desenhar(ctx, caixa, original.rotation)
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

    /// Tamanho da página como aparece na tela (girada).
    static func tamanhoNaTela(caixa: CGRect, rotacao: Int) -> CGSize {
        let giro = ((rotacao % 360) + 360) % 360
        return (giro == 90 || giro == 270) ? CGSize(width: caixa.height, height: caixa.width) : caixa.size
    }

    /// Retângulo da tela (origem em cima à esquerda) convertido para a mídia (origem em baixo à esquerda).
    static func caixaNaMidia(_ tela: CGRect, midia: CGRect, rotacao: Int) -> CGRect {
        let a = CamadaTexto.mapearParaMidia(x: tela.minX, y: tela.minY, mediaW: midia.width, mediaH: midia.height, rotacao: rotacao)
        let b = CamadaTexto.mapearParaMidia(x: tela.maxX, y: tela.maxY, mediaW: midia.width, mediaH: midia.height, rotacao: rotacao)
        let x0 = min(a.x, b.x), x1 = max(a.x, b.x)
        let y0 = min(a.y, b.y), y1 = max(a.y, b.y)
        return CGRect(x: midia.minX + x0, y: midia.minY + midia.height - y1, width: x1 - x0, height: y1 - y0)
    }

    /// Largura de uma linha de texto na fonte dada, em pontos.
    static func largura(de texto: String, fonte: CTFont) -> CGFloat {
        let linha = CTLineCreateWithAttributedString(NSAttributedString(string: texto, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): fonte]))
        return CGFloat(CTLineGetTypographicBounds(linha, nil, nil, nil))
    }

    static func fonte(_ tamanho: CGFloat, negrito: Bool = false) -> CTFont {
        CTFontCreateWithName((negrito ? "Helvetica-Bold" : "Helvetica") as CFString, tamanho, nil)
    }

    /// Desenha texto dentro da caixa da tela, girado como a página. Usa a mesma orientação do OCR.
    static func desenharTexto(_ texto: String, tela: CGRect, fonte: CTFont, cor: CGColor, midia: CGRect, rotacao: Int, ctx: CGContext) {
        let r = caixaNaMidia(tela, midia: midia, rotacao: rotacao)
        let linha = CTLineCreateWithAttributedString(NSAttributedString(string: texto, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): fonte,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): cor,
        ]))
        let (origem, angulo) = origemEAngulo(r, rotacao: rotacao)
        ctx.saveGState()
        ctx.translateBy(x: origem.x, y: origem.y)
        ctx.rotate(by: angulo)
        ctx.textPosition = .zero
        CTLineDraw(linha, ctx)
        ctx.restoreGState()
    }

    /// Marca d'água de texto ou imagem, centrada no ponto da tela, com opacidade e ângulo (em graus, horário na tela).
    /// Soma a rotação da página, para que o ângulo valha como visto na tela (mesmo sentido do OCR).
    static func desenharMarca(_ conteudo: (CGContext) -> Void, centro: CGPoint, opacidade: CGFloat, graus: Double, rotacao: Int = 0, ctx: CGContext) {
        ctx.saveGState()
        ctx.setAlpha(opacidade)
        ctx.translateBy(x: centro.x, y: centro.y)
        ctx.rotate(by: CGFloat(Double(rotacao) - graus) * .pi / 180)
        conteudo(ctx)
        ctx.restoreGState()
    }

    /// Origem e ângulo da linha, para que o texto leia no sentido da página como aparece na tela.
    private static func origemEAngulo(_ r: CGRect, rotacao: Int) -> (CGPoint, CGFloat) {
        let giro = ((rotacao % 360) + 360) % 360
        switch giro {
        case 90: return (CGPoint(x: r.maxX, y: r.minY), .pi / 2)
        case 180: return (CGPoint(x: r.maxX, y: r.maxY), .pi)
        case 270: return (CGPoint(x: r.minX, y: r.maxY), -.pi / 2)
        default: return (CGPoint(x: r.minX, y: r.minY), 0)
        }
    }
}

/// Carimbo: anotação de tipo Stamp com aparência própria, como a assinatura. Move e apaga como as outras anotações.
final class CarimboAnotacao: PDFAnnotation {
    private let texto: String

    init(bounds: CGRect, texto: String) {
        self.texto = texto
        super.init(bounds: bounds, forType: .stamp, withProperties: nil)
    }

    required init?(coder: NSCoder) {
        texto = ""
        super.init(coder: coder)
    }

    override func draw(with box: PDFDisplayBox, in context: CGContext) {
        let vermelho = CGColor(red: 0.75, green: 0.1, blue: 0.1, alpha: 1)
        context.saveGState()
        context.setStrokeColor(vermelho)
        context.setLineWidth(2)
        context.stroke(bounds.insetBy(dx: 2, dy: 2))
        // Em páginas giradas, a caixa na mídia fica deitada: mede e gira o texto como visto na tela.
        let giro = ((page?.rotation ?? 0) % 360 + 360) % 360
        let deitada = giro == 90 || giro == 270
        let altTela = deitada ? bounds.width : bounds.height
        let fonte = PaginaMarcada.fonte(max(10, altTela * 0.42), negrito: true)
        let linha = CTLineCreateWithAttributedString(NSAttributedString(string: texto, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): fonte,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): vermelho,
        ]))
        let largura = CTLineGetTypographicBounds(linha, nil, nil, nil)
        context.translateBy(x: bounds.midX, y: bounds.midY)
        context.rotate(by: CGFloat(giro) * .pi / 180)
        context.textPosition = CGPoint(x: -CGFloat(largura) / 2, y: -altTela * 0.16)
        CTLineDraw(linha, context)
        context.restoreGState()
    }
}
