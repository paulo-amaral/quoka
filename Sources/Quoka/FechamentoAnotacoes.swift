import SwiftUI
import AppKit

/// Pergunta antes de fechar a janela quando há anotações não salvas.
/// Fica como delegate da janela e repassa para o delegate original qualquer outro evento.
struct GuardaFechamento: NSViewRepresentable {
    let modelo: DocumentModel

    func makeCoordinator() -> Guarda { Guarda(modelo: modelo) }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let guarda = context.coordinator
        DispatchQueue.main.async { [weak view] in
            guard let janela = view?.window, !(janela.delegate is Guarda) else { return }
            guarda.original = janela.delegate
            janela.delegate = guarda
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    @MainActor
    final class Guarda: NSObject, NSWindowDelegate {
        let modelo: DocumentModel
        var original: NSWindowDelegate?

        init(modelo: DocumentModel) {
            self.modelo = modelo
        }

        func windowShouldClose(_ sender: NSWindow) -> Bool {
            modelo.podeDescartarAlteracoes()
        }

        override func forwardingTarget(for aSelector: Selector!) -> Any? {
            original
        }

        override func responds(to aSelector: Selector!) -> Bool {
            super.responds(to: aSelector) || (original?.responds(to: aSelector) ?? false)
        }
    }
}

/// Delegate do app: pergunta antes de sair com ⌘Q.
final class Encerramento: NSObject, NSApplicationDelegate {
    @MainActor static weak var modelo: DocumentModel?

    @MainActor
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let modelo = Self.modelo else { return .terminateNow }
        return modelo.podeDescartarAlteracoes() ? .terminateNow : .terminateCancel
    }
}
