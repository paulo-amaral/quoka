import SwiftUI

/// Ajuda > Atalhos de teclado. Lista os atalhos das abas a partir de `Comando.grupos`,
/// a mesma fonte da barra, para a lista nunca divergir dos atalhos reais.
struct AtalhosView: View {
    @EnvironmentObject var modelo: DocumentModel
    @ObservedObject var ia: ControladorIA

    var body: some View {
        Form {
            ForEach(AbaFerramentas.allCases) { aba in
                let comandos = Comando.grupos(aba, modelo: modelo, ia: ia).joined().filter { $0.atalho != nil }
                if !comandos.isEmpty {
                    Section(aba.rawValue) {
                        ForEach(comandos) { comando in
                            LabeledContent {
                                Text(comando.atalho!.texto)
                                    .font(.body.monospaced())
                            } label: {
                                Label(comando.titulo, systemImage: comando.simbolo)
                            }
                        }
                    }
                }
            }
            Section {
                Text("Os atalhos de Arquivo e Editar (abrir, salvar, desfazer, buscar) aparecem nos próprios menus.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 380, minHeight: 420)
    }
}

/// Item do menu Ajuda. É uma view para ter acesso ao openWindow.
struct ItemMenuAtalhos: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Atalhos de teclado") { openWindow(id: AtalhosView.janela) }
            .keyboardShortcut("/", modifiers: [.command, .shift])
    }
}

extension AtalhosView {
    static let janela = "atalhos"
}
