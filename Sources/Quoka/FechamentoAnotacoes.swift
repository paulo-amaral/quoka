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

/// Delegate do app: pergunta antes de sair com ⌘Q, mantém o app vivo com o ícone da barra de menus
/// e atende os Serviços do Finder ("Abrir no Quoka" e "OCR com o Quoka").
final class Encerramento: NSObject, NSApplicationDelegate {
    @MainActor static weak var modelo: DocumentModel?
    /// Reabre a janela principal quando ela foi fechada. Preenchido pelo ícone da barra de menus.
    @MainActor static var abrirJanela: (() -> Void)?

    @MainActor
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let modelo = Self.modelo else { return .terminateNow }
        return modelo.podeDescartarAlteracoes() ? .terminateNow : .terminateCancel
    }

    /// Com o ícone na barra de menus ligado, fechar a última janela não encerra o app.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !BarraMenusQuoka.ativa
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = self
    }

    /// Serviço "Abrir no Quoka" (NSServices, NSMessage "abrirNoQuoka").
    @MainActor
    @objc(abrirNoQuoka:userData:error:)
    func abrirNoQuoka(_ pboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard let arquivo = Self.pdf(no: pboard) else {
            error.pointee = "Selecione um arquivo PDF." as NSString
            return
        }
        Self.abrir(arquivo)
    }

    /// Serviço "OCR com o Quoka" (NSServices, NSMessage "ocrNoQuoka").
    @MainActor
    @objc(ocrNoQuoka:userData:error:)
    func ocrNoQuoka(_ pboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard let arquivo = Self.pdf(no: pboard) else {
            error.pointee = "Selecione um arquivo PDF." as NSString
            return
        }
        Self.abrir(arquivo) { $0.reconhecerTextoOCR() }
    }

    /// Primeiro PDF da área de transferência, vindo do Finder.
    @MainActor
    private static func pdf(no pboard: NSPasteboard) -> URL? {
        let urls = pboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        return urls?.first { $0.pathExtension.lowercased() == "pdf" }
    }

    /// Abre o arquivo na janela principal. A ação extra só roda se o arquivo abriu de fato.
    @MainActor
    private static func abrir(_ arquivo: URL, depois acao: ((DocumentModel) -> Void)? = nil) {
        guard let modelo else { return }
        NSApp.activate(ignoringOtherApps: true)
        if !NSApp.windows.contains(where: { $0.isVisible && $0.canBecomeMain }) {
            abrirJanela?()
        }
        modelo.abrir(arquivo)
        guard modelo.url == arquivo else { return }
        acao?(modelo)
    }
}
