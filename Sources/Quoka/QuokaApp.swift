import SwiftUI
import AppKit
import QuokaCore

@main
struct QuokaApp: App {
    @NSApplicationDelegateAdaptor(Encerramento.self) private var encerramento
    @StateObject private var modelo = DocumentModel()

    var body: some Scene {
        WindowGroup("Quoka") {
            ContentView()
                .environmentObject(modelo)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Abrir…") { modelo.abrirPainel() }
                    .keyboardShortcut("o")
                MenuRecentes(modelo: modelo)
            }
            CommandGroup(replacing: .saveItem) {
                Button("Salvar") { modelo.salvar() }
                    .keyboardShortcut("s")
                Button("Salvar como…") { modelo.salvarComo() }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .undoRedo) {
                Button("Desfazer") { if !Self.editandoTexto("undo:") { modelo.desfazer() } }
                    .keyboardShortcut("z")
                Button("Refazer") { if !Self.editandoTexto("redo:") { modelo.refazer() } }
                    .keyboardShortcut("z", modifiers: [.command, .shift])
            }
            CommandGroup(after: .textEditing) {
                Button("Buscar") { modelo.alternarBusca() }
                    .keyboardShortcut("f")
            }
            CommandMenu("Anotar") {
                Button("Destacar") { modelo.marcarSelecao(.destaque, .amarelo) }
                    .keyboardShortcut("h", modifiers: [.command, .option])
                Menu("Destacar com cor") {
                    ForEach(CorAnotacao.allCases, id: \.self) { cor in
                        Button(cor.nome) { modelo.marcarSelecao(.destaque, cor) }
                    }
                }
                Button("Sublinhar") { modelo.marcarSelecao(.sublinhado, .amarelo) }
                    .keyboardShortcut("u", modifiers: [.command, .option])
                Divider()
                Button("Nova nota…") { modelo.pedirNota() }
                    .keyboardShortcut("n", modifiers: [.command, .option])
            }
            CommandMenu("Visualizar") {
                Button("Ampliar") { modelo.zoom(aumentar: true) }
                    .keyboardShortcut("+")
                Button("Reduzir") { modelo.zoom(aumentar: false) }
                    .keyboardShortcut("-")
                Button("Girar página") { modelo.girarPagina() }
            }
        }
    }
}

/// Menu Arquivo > Abrir recente. É uma view própria para atualizar quando a lista muda.
private struct MenuRecentes: View {
    @ObservedObject var modelo: DocumentModel

    var body: some View {
        Menu("Abrir recente") {
            ForEach(modelo.recentes, id: \.self) { arquivo in
                Button(arquivo.lastPathComponent) { modelo.abrir(arquivo) }
            }
            if !modelo.recentes.isEmpty {
                Divider()
                Button("Limpar lista") { modelo.limparRecentes() }
            }
        }
        .disabled(modelo.recentes.isEmpty)
    }
}

extension QuokaApp {
    /// Com um campo de texto em edição (ex.: busca), ⌘Z/⇧⌘Z ficam com o texto, não com as anotações.
    static func editandoTexto(_ acao: String) -> Bool {
        guard NSApp.keyWindow?.firstResponder is NSTextView else { return false }
        return NSApp.sendAction(Selector(acao), to: nil, from: nil)
    }
}
