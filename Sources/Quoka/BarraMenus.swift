import SwiftUI
import AppKit
import QuokaCore

/// Ícone na barra de menus: abrir, OCR e resumo sem trazer a janela principal para o primeiro plano à força.
enum BarraMenusQuoka {
    static let chavePreferencia = "quoka.mostrarBarraMenus"
    static let janelaPrincipal = "principal"
    /// Quantos arquivos recentes aparecem no menu.
    static let maximoRecentes = 8

    /// Ligada por padrão. Lida também pelo delegate, para saber se fechar a última janela encerra o app.
    static var ativa: Bool {
        UserDefaults.standard.object(forKey: chavePreferencia) as? Bool ?? true
    }
}

/// Conteúdo do menu do ícone. Cada arquivo abre numa aba; a janela volta se tinha sido fechada.
struct MenuBarQuoka: View {
    @Environment(\.openWindow) private var abrirJanela

    var body: some View {
        Button("Abrir PDF…") { Abas.escolherEAbrir() }
        Menu("Recentes") {
            ForEach(DocumentModel.recentesSalvos.prefix(BarraMenusQuoka.maximoRecentes), id: \.self) { arquivo in
                Button(arquivo.lastPathComponent) { Abas.abrir(arquivo) }
            }
        }
        .disabled(DocumentModel.recentesSalvos.isEmpty)
        Divider()
        Button("OCR de um PDF…") { Abas.escolherEAbrir { $0.reconhecerTextoOCR() } }
        Button("Resumir com IA…") { Abas.escolherEAbrir { $0.painelIAVisivel = true } }
        Divider()
        Button("Mostrar Quoka") { mostrarJanela() }
        Button("Sair") { NSApp.terminate(nil) }
    }

    private func mostrarJanela() {
        NSApp.activate(ignoringOtherApps: true)
        if !NSApp.windows.contains(where: { $0.isVisible && $0.canBecomeMain }) {
            abrirJanela(id: BarraMenusQuoka.janelaPrincipal)
        }
    }
}

/// Aba "Geral" de Ajustes (⌘,): preferências do app que não são de IA.
struct PreferenciasGeraisView: View {
    @AppStorage(BarraMenusQuoka.chavePreferencia) private var mostrarBarra = true

    var body: some View {
        Form {
            Section("Janela") {
                Toggle("Mostrar na barra de menus", isOn: $mostrarBarra)
                Text("Vale ao abrir o Quoka de novo. Com o ícone ligado, fechar a última janela não encerra o app.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .padding()
    }
}
