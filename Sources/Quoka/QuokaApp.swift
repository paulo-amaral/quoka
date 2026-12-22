import SwiftUI
import PDFKit
import UniformTypeIdentifiers

@main
struct QuokaApp: App {
    var body: some Scene {
        WindowGroup("Quoka") { ContentView() }
            .commands {
                CommandGroup(replacing: .newItem) {
                    Button("Abrir…") { NotificationCenter.default.post(name: .quokaOpen, object: nil) }
                        .keyboardShortcut("o")
                }
            }
    }
}

extension Notification.Name { static let quokaOpen = Notification.Name("quokaOpen") }

struct ContentView: View {
    @State private var document: PDFDocument?
    @State private var title = "Quoka"

    var body: some View {
        Group {
            if let document {
                PDFKitView(document: document)
            } else {
                VStack(spacing: 12) {
                    Text("Arraste um PDF aqui ou pressione ⌘O").foregroundStyle(.secondary)
                    Button("Abrir PDF…", action: open)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle(title)
        .frame(minWidth: 800, minHeight: 600)
        .onReceive(NotificationCenter.default.publisher(for: .quokaOpen)) { _ in open() }
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            _ = providers.first?.loadObject(ofClass: URL.self) { url, _ in
                if let url { DispatchQueue.main.async { load(url) } }
            }
            return true
        }
    }

    private func open() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf]
        if panel.runModal() == .OK, let url = panel.url { load(url) }
    }

    private func load(_ url: URL) {
        guard let doc = PDFDocument(url: url) else { return }
        document = doc
        title = url.deletingPathExtension().lastPathComponent
    }
}

struct PDFKitView: NSViewRepresentable {
    let document: PDFDocument
    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.document = document
        return view
    }
    func updateNSView(_ view: PDFView, context: Context) {
        if view.document !== document { view.document = document }
    }
}
