import SwiftUI
import AppKit
import QuokaCore

@main
struct QuokaApp: App {
    @NSApplicationDelegateAdaptor(Encerramento.self) private var encerramento
    /// Só para listar os atalhos: a janela de atalhos não depende de um documento aberto.
    @StateObject private var modeloAtalhos = DocumentModel()

    var body: some Scene {
        // Uma janela só, com uma aba por documento (Abas).
        Window("Quoka", id: BarraMenusQuoka.janelaPrincipal) {
            JanelaPrincipal(abas: .compartilhadas)
        }
        .defaultSize(width: 1100, height: 750)
        // Só os menus padrão do macOS: os demais comandos e seus atalhos ficam na BarraFerramentas.
        .commands { ComandosQuoka() }
        Window("Atalhos de teclado", id: AtalhosView.janela) {
            AtalhosView(ia: modeloAtalhos.ia)
                .environmentObject(modeloAtalhos)
        }
        .defaultSize(width: 420, height: 560)
        MenuBarExtra("Quoka", systemImage: "doc.text.magnifyingglass", isInserted: .constant(BarraMenusQuoka.ativa)) {
            MenuBarQuoka()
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

/// Menus Arquivo e Editar. Agem sobre o documento da aba em primeiro plano.
private struct ComandosQuoka: Commands {
    @FocusedObject private var modelo: DocumentModel?

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Nova aba") { Abas.compartilhadas.nova() }
                .keyboardShortcut("t")
            Button("Abrir…") { Abas.escolherEAbrir() }
                .keyboardShortcut("o")
            MenuRecentes()
        }
        CommandGroup(replacing: .saveItem) {
            Button("Fechar aba") { Abas.compartilhadas.fechar(Abas.compartilhadas.ativa) }
                .keyboardShortcut("w")
            Divider()
            Button("Salvar") { modelo?.salvar() }
                .keyboardShortcut("s")
                .disabled(modelo?.document == nil)
            Button("Salvar como…") { modelo?.salvarComo() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(modelo?.document == nil)
            Button("Reverter ao último salvo…") { modelo?.reverter() }
                .disabled(modelo?.temAlteracoes != true)
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Desfazer") { if !QuokaApp.editandoTexto("undo:") { modelo?.desfazer() } }
                .keyboardShortcut("z")
            Button("Refazer") { if !QuokaApp.editandoTexto("redo:") { modelo?.refazer() } }
                .keyboardShortcut("z", modifiers: [.command, .shift])
        }
        CommandGroup(after: .textEditing) {
            Button("Buscar") { modelo?.alternarBusca() }
                .keyboardShortcut("f")
                .disabled(modelo?.document == nil)
        }
        CommandGroup(before: .windowList) {
            Button("Próxima aba") { Abas.compartilhadas.passar(1) }
                .keyboardShortcut(.tab, modifiers: .control)
            Button("Aba anterior") { Abas.compartilhadas.passar(-1) }
                .keyboardShortcut(.tab, modifiers: [.control, .shift])
            Divider()
        }
        CommandGroup(after: .help) {
            ItemMenuAtalhos()
        }
    }
}

/// Menu Arquivo > Abrir recente. É uma view própria para atualizar quando a lista muda.
private struct MenuRecentes: View {
    var body: some View {
        let recentes = DocumentModel.recentesSalvos
        Menu("Abrir recente") {
            ForEach(recentes, id: \.self) { arquivo in
                Button(arquivo.lastPathComponent) { Abas.abrir(arquivo) }
            }
            if !recentes.isEmpty {
                Divider()
                Button("Limpar lista") { DocumentModel.limparRecentesSalvos() }
            }
        }
        .disabled(recentes.isEmpty)
    }
}

extension QuokaApp {
    /// Com um campo de texto em edição (ex.: busca), ⌘Z/⇧⌘Z ficam com o texto, não com as anotações.
    static func editandoTexto(_ acao: String) -> Bool {
        guard NSApp.keyWindow?.firstResponder is NSTextView else { return false }
        return NSApp.sendAction(Selector(acao), to: nil, from: nil)
    }
}
