import SwiftUI
import AppKit
import PDFKit
import QuokaCore

/// Ação de desenho para desfazer (traço adicionado ou apagado pela borracha).
enum AcaoDesenho {
    case adicionado(pagina: PDFPage, anotacao: PDFAnnotation)
    case removido(pagina: PDFPage, anotacao: PDFAnnotation)
}

/// Camada transparente sobre o PDFView para desenhar (PDFAnnotation ink) ou apagar traços.
struct OverlayDesenho: NSViewRepresentable {
    @ObservedObject var modelo: DocumentModel

    func makeNSView(context: Context) -> CanvasDesenhoView {
        let view = CanvasDesenhoView()
        view.modelo = modelo
        return view
    }

    func updateNSView(_ view: CanvasDesenhoView, context: Context) {
        view.modelo = modelo
        view.needsDisplay = true
    }
}

@MainActor
final class CanvasDesenhoView: NSView {
    weak var modelo: DocumentModel?
    private var tracoAtual: [CGPoint] = []
    private var paginaAtual: PDFPage?

    override var isFlipped: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard tracoAtual.count > 1, let modelo else { return }
        let path = NSBezierPath()
        path.move(to: tracoAtual[0])
        for pt in tracoAtual.dropFirst() { path.line(to: pt) }
        path.lineWidth = CGFloat(modelo.desenho.espessura.pontos)
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        BarraDesenho.nsColor(modelo.desenho.cor).setStroke()
        path.stroke()
    }

    override func mouseDown(with event: NSEvent) {
        guard let modelo, let pdfView = modelo.pdfView else { return }
        let local = convert(event.locationInWindow, from: nil)
        let pontoPDFView = pdfView.convert(event.locationInWindow, from: nil)

        if modelo.desenho.ferramenta == .borracha {
            apagarEm(pontoPDFView: pontoPDFView, pdfView: pdfView, modelo: modelo)
            return
        }

        paginaAtual = pdfView.page(for: pontoPDFView, nearest: true)
        tracoAtual = [local]
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let modelo, let pdfView = modelo.pdfView else { return }
        if modelo.desenho.ferramenta == .borracha {
            let pontoPDFView = pdfView.convert(event.locationInWindow, from: nil)
            apagarEm(pontoPDFView: pontoPDFView, pdfView: pdfView, modelo: modelo)
            return
        }
        let local = convert(event.locationInWindow, from: nil)
        tracoAtual.append(local)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard let modelo, let pdfView = modelo.pdfView,
              modelo.desenho.ferramenta == .caneta,
              let pagina = paginaAtual,
              tracoAtual.count >= 2 else {
            tracoAtual = []
            paginaAtual = nil
            needsDisplay = true
            return
        }

        let pontosNaPagina: [CGPoint] = tracoAtual.compactMap { pt in
            let naJanela = convert(pt, to: nil)
            let naPDFView = pdfView.convert(naJanela, from: nil)
            return pdfView.convert(naPDFView, to: pagina)
        }
        tracoAtual = []
        paginaAtual = nil
        needsDisplay = true

        guard pontosNaPagina.count >= 2 else { return }
        let espessura = CGFloat(modelo.desenho.espessura.pontos)
        let minX = (pontosNaPagina.map(\.x).min() ?? 0) - espessura * 2
        let minY = (pontosNaPagina.map(\.y).min() ?? 0) - espessura * 2
        let maxX = (pontosNaPagina.map(\.x).max() ?? 0) + espessura * 2
        let maxY = (pontosNaPagina.map(\.y).max() ?? 0) + espessura * 2
        let bounds = CGRect(x: minX, y: minY, width: max(1, maxX - minX), height: max(1, maxY - minY))

        let anotacao = PDFAnnotation(bounds: bounds, forType: .ink, withProperties: nil)
        let path = NSBezierPath()
        let p0 = pontosNaPagina[0]
        path.move(to: CGPoint(x: p0.x - bounds.minX, y: p0.y - bounds.minY))
        for p in pontosNaPagina.dropFirst() {
            path.line(to: CGPoint(x: p.x - bounds.minX, y: p.y - bounds.minY))
        }
        let borda = PDFBorder()
        borda.lineWidth = espessura
        anotacao.border = borda
        anotacao.color = BarraDesenho.nsColor(modelo.desenho.cor)
        anotacao.add(path)

        pagina.addAnnotation(anotacao)
        modelo.registrarAcaoDesenho(.adicionado(pagina: pagina, anotacao: anotacao))
    }

    private func apagarEm(pontoPDFView: CGPoint, pdfView: PDFView, modelo: DocumentModel) {
        guard let pagina = pdfView.page(for: pontoPDFView, nearest: true) else { return }
        let pontoPagina = pdfView.convert(pontoPDFView, to: pagina)
        for anotacao in pagina.annotations.reversed() where anotacao.type == "Ink" {
            if anotacao.bounds.insetBy(dx: -8, dy: -8).contains(pontoPagina) {
                pagina.removeAnnotation(anotacao)
                modelo.registrarAcaoDesenho(.removido(pagina: pagina, anotacao: anotacao))
                break
            }
        }
    }
}
