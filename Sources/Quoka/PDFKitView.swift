import SwiftUI
import PDFKit

/// Visualização PDF (PDFKit). Avisa o modelo ao trocar de página ou de zoom.
struct PDFKitView: NSViewRepresentable {
    let modelo: DocumentModel

    func makeCoordinator() -> Coordenador { Coordenador(modelo: modelo) }

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displaysPageBreaks = true
        view.backgroundColor = .underPageBackgroundColor
        modelo.pdfView = view
        let centro = NotificationCenter.default
        centro.addObserver(context.coordinator, selector: #selector(Coordenador.paginaMudou),
                           name: .PDFViewPageChanged, object: view)
        centro.addObserver(context.coordinator, selector: #selector(Coordenador.escalaMudou),
                           name: .PDFViewScaleChanged, object: view)
        return view
    }

    func updateNSView(_ view: PDFView, context: Context) {}

    @MainActor
    final class Coordenador: NSObject {
        let modelo: DocumentModel

        init(modelo: DocumentModel) {
            self.modelo = modelo
        }

        @objc func paginaMudou() { modelo.paginaMudou() }
        @objc func escalaMudou() { modelo.escalaMudou() }
    }
}
