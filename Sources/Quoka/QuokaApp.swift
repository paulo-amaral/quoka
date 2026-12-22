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
                Divider()
                Button("Proteger com senha…") { modelo.protegendo = true }
                    .keyboardShortcut("p", modifiers: [.command, .option])
                    .disabled(modelo.document == nil)
                Button("Remover senha…") { modelo.removerSenha() }
                    .disabled(modelo.document == nil)
                Button("Achatar e salvar como…") { modelo.achatarSalvandoComo() }
                    .disabled(modelo.document == nil)
                Divider()
                Button("Propriedades…") { modelo.propriedades = true }
                    .disabled(modelo.document == nil)
            }
            CommandMenu("Documento") {
                Button("Reconhecer texto (OCR)") { modelo.reconhecerTextoOCR() }
                    .disabled(modelo.document == nil || modelo.ocrProgresso != nil)
                Divider()
                // Sem macOS 15, o rótulo explica por que o item está desligado.
                Button(CapacidadesApp.atuais.offlineTranslation ? "Traduzir seleção ou página…" : "Traduzir (requer macOS 15)") {
                    modelo.traducaoVisivel.toggle()
                }
                .disabled(modelo.document == nil || !CapacidadesApp.atuais.offlineTranslation)
                Divider()
                Button("Exportar como imagens…") { modelo.exportandoImagens = true }
                    .disabled(modelo.document == nil)
                Button("Criar PDF a partir de imagens…") { modelo.criandoPDFDeImagens = true }
                Button("Extrair imagens…") { modelo.extrairImagensComPainel() }
                    .disabled(modelo.document == nil)
                Divider()
                Button("Comprimir PDF…") { modelo.comprimindo = true }
                    .disabled(modelo.document == nil)
                Button("Ajustar cores…") { modelo.ajustandoCores = true }
                    .disabled(modelo.document == nil)
            }
            CommandMenu("Assinar") {
                Button("Assinar…") { modelo.assinando = true }
                    .keyboardShortcut("s", modifiers: [.command, .option])
                    .disabled(modelo.document == nil)
                Button("Cancelar colocação") { modelo.cancelarColocacao() }
                    .disabled(modelo.colocando == nil)
            }
            CommandMenu("Formulário") {
                Button("Limpar formulário") { modelo.limparFormulario() }
                    .disabled(modelo.document == nil)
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
            CommandMenu("Páginas") {
                Button(modelo.organizando ? "Sair do modo Organizar" : "Organizar páginas") {
                    modelo.organizando.toggle()
                }
                .keyboardShortcut("o", modifiers: [.command, .option])
                Button("Selecionar todas") { modelo.selecao.selecionarTudo(total: modelo.totalPaginas) }
                    .keyboardShortcut("a", modifiers: [.command, .option])
                Divider()
                Button("Girar à esquerda") { modelo.girarSelecionadas(-90) }
                    .keyboardShortcut("[")
                Button("Girar à direita") { modelo.girarSelecionadas(90) }
                    .keyboardShortcut("]")
                Button("Duplicar") { modelo.duplicarSelecionadas() }
                    .keyboardShortcut("d")
                Button("Apagar") { modelo.apagarSelecionadas() }
                    .keyboardShortcut(.delete, modifiers: .command)
                Divider()
                Button("Extrair selecionadas…") { modelo.extrairSelecionadas() }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
                Button("Inserir PDF antes da seleção…") { modelo.inserirPDF(antes: true) }
                Button("Inserir PDF depois da seleção…") { modelo.inserirPDF(antes: false) }
                Button("Juntar PDFs…") { modelo.juntando = true }
                Menu("Dividir") {
                    Button("Por intervalos…") { modelo.dividirPorIntervalos() }
                    Button("A cada N páginas…") { modelo.dividirACadaN() }
                    Button("Por capítulos do sumário") { modelo.dividirPorCapitulos() }
                }
                Divider()
                Button("Remover páginas em branco…") { modelo.removerPaginasEmBranco() }
            }
            CommandMenu("Marcar") {
                Button("Números, marca d'água e carimbo…") { modelo.marcando = true }
                    .keyboardShortcut("m", modifiers: [.command, .shift])
                    .disabled(modelo.document == nil)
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
            CommandMenu("IA") {
                Button("Perguntar ao PDF") { modelo.painelIAVisivel.toggle() }
                    .keyboardShortcut("j")
                Divider()
                Button("Resumir documento") { modelo.resumirIA(paginasSelecionadas: false) }
                    .disabled(modelo.document == nil)
                Button("Resumir páginas selecionadas") { modelo.resumirIA(paginasSelecionadas: true) }
                    .disabled(modelo.document == nil)
                Divider()
                Button("Parar") { modelo.ia.parar() }
                    .keyboardShortcut(".", modifiers: .command)
                    .disabled(!modelo.ia.ocupado)
            }
        }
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
