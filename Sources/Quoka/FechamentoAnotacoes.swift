import SwiftUI
import AppKit

/// Pergunta antes de fechar a janela quando alguma aba tem alterações não salvas.
/// Fica como delegate da janela e repassa para o delegate original qualquer outro evento.
struct GuardaFechamento: NSViewRepresentable {
    let podeFechar: () -> Bool

    func makeCoordinator() -> Guarda { Guarda(podeFechar: podeFechar) }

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
        let podeFechar: () -> Bool
        var original: NSWindowDelegate?

        init(podeFechar: @escaping () -> Bool) {
            self.podeFechar = podeFechar
        }

        func windowShouldClose(_ sender: NSWindow) -> Bool {
            podeFechar()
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
    /// ⌘Q pergunta, aba por aba, o que fazer com as alterações não salvas.
    @MainActor
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Abas.compartilhadas.podeFecharTudo() ? .terminateNow : .terminateCancel
    }

    /// Com o ícone na barra de menus ligado, fechar a última janela não encerra o app.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !BarraMenusQuoka.ativa
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = self
    }

    /// "Abrir com > Quoka" e duplo clique no Finder: cada PDF numa aba.
    @MainActor
    func application(_ application: NSApplication, open urls: [URL]) {
        for arquivo in urls where arquivo.pathExtension.lowercased() == "pdf" {
            Abas.abrir(arquivo)
        }
    }

    /// Serviço "Abrir no Quoka" (NSServices, NSMessage "abrirNoQuoka").
    @MainActor
    @objc(abrirNoQuoka:userData:error:)
    func abrirNoQuoka(_ pboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard let arquivo = Self.pdf(no: pboard) else {
            error.pointee = "Selecione um arquivo PDF." as NSString
            return
        }
        Abas.abrir(arquivo)
    }

    /// Serviço "OCR com o Quoka" (NSServices, NSMessage "ocrNoQuoka").
    @MainActor
    @objc(ocrNoQuoka:userData:error:)
    func ocrNoQuoka(_ pboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard let arquivo = Self.pdf(no: pboard) else {
            error.pointee = "Selecione um arquivo PDF." as NSString
            return
        }
        Abas.abrir(arquivo) { $0.reconhecerTextoOCR() }
    }

    /// Primeiro PDF da área de transferência, vindo do Finder.
    @MainActor
    private static func pdf(no pboard: NSPasteboard) -> URL? {
        let urls = pboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        return urls?.first { $0.pathExtension.lowercased() == "pdf" }
    }
}
