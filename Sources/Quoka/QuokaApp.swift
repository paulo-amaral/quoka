import SwiftUI

@main
struct QuokaApp: App {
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
            CommandGroup(after: .textEditing) {
                Button("Buscar") { modelo.alternarBusca() }
                    .keyboardShortcut("f")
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
