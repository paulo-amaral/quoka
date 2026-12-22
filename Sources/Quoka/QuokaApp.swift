import SwiftUI
import AppKit
import QuokaCore

@main
struct QuokaApp: App {
    @NSApplicationDelegateAdaptor(Encerramento.self) private var encerramento
    @StateObject private var modelo = DocumentModel()

    var body: some Scene {
        WindowGroup("Quoka", id: BarraMenusQuoka.janelaPrincipal) {
            ContentView()
                .environmentObject(modelo)
        }
        // Arquivos abertos pelo Finder vão para a janela existente, não criam outra vazia.
        .handlesExternalEvents(matching: [])
        .defaultSize(width: 1100, height: 750)
        // Só os menus padrão do macOS: os demais comandos e seus atalhos ficam na BarraFerramentas.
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
            CommandGroup(after: .help) {
                ItemMenuAtalhos()
            }
        }
        Window("Atalhos de teclado", id: AtalhosView.janela) {
            AtalhosView(ia: modelo.ia)
                .environmentObject(modelo)
        }
        .defaultSize(width: 420, height: 560)
        MenuBarExtra("Quoka", systemImage: "doc.text.magnifyingglass", isInserted: .constant(BarraMenusQuoka.ativa)) {
            MenuBarQuoka(modelo: modelo)
        }
        Settings {
            TabView {
                PreferenciasGeraisView()
                    .tabItem { Label("Geral", systemImage: "gearshape") }
                PreferenciasIAView()
                    .tabItem { Label("IA", systemImage: "sparkles") }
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
