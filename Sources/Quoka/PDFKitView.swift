import SwiftUI
import PDFKit

/// Visualização PDF (PDFKit). Avisa o modelo ao trocar de página ou de zoom.
struct PDFKitView: NSViewRepresentable {
    let modelo: DocumentModel

    func makeCoordinator() -> Coordenador { Coordenador(modelo: modelo) }

    func makeNSView(context: Context) -> PDFView {
        let view = PDFViewComMenu(modelo: modelo)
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

/// PDFView com item "Perguntar à IA" no menu de contexto da seleção (A5).
@MainActor
private final class PDFViewComMenu: PDFView {
    private weak var modelo: DocumentModel?

    init(modelo: DocumentModel) {
        self.modelo = modelo
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event) ?? NSMenu()
        guard let selecao = currentSelection?.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !selecao.isEmpty else {
            return menu
        }
        if !menu.items.isEmpty {
            menu.insertItem(.separator(), at: 0)
        }
        let item = NSMenuItem(
            title: "Perguntar à IA",
            action: #selector(perguntarIA),
            keyEquivalent: ""
        )
        item.target = self
        menu.insertItem(item, at: 0)
        return menu
    }

    @objc private func perguntarIA() {
        modelo?.prepararPerguntaSobreSelecao()
    }
}
