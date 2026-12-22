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

/// Conteúdo do menu do ícone. Cada ação que mexe no documento reabre a janela, se ela foi fechada.
struct MenuBarQuoka: View {
    @ObservedObject var modelo: DocumentModel
    @Environment(\.openWindow) private var abrirJanela

    var body: some View {
        Group {
            itens
        }
        .onAppear {
            Encerramento.abrirJanela = { [abrirJanela] in
                abrirJanela(id: BarraMenusQuoka.janelaPrincipal)
            }
        }
    }

    @ViewBuilder
    private var itens: some View {
        Button("Abrir PDF…") {
            mostrarJanela()
            modelo.abrirPainel()
        }
        Menu("Recentes") {
            ForEach(modelo.recentes.prefix(BarraMenusQuoka.maximoRecentes), id: \.self) { arquivo in
                Button(arquivo.lastPathComponent) {
                    mostrarJanela()
                    modelo.abrir(arquivo)
                }
            }
            if modelo.recentes.isEmpty {
                Text("Nenhum arquivo recente")
            }
        }
        .disabled(modelo.recentes.isEmpty)
        Divider()
        Button("OCR de um PDF…") {
            escolherPDF { modelo.reconhecerTextoOCR() }
        }
        Button("Resumir com IA…") {
            escolherPDF { modelo.painelIAVisivel = true }
        }
        Divider()
        Button("Mostrar Quoka") { mostrarJanela() }
        Button("Sair") { NSApp.terminate(nil) }
    }

    /// Traz a janela de volta se ela foi fechada, e ativa o app.
    private func mostrarJanela() {
        NSApp.activate(ignoringOtherApps: true)
        let aberta = NSApp.windows.contains { $0.isVisible && $0.canBecomeMain }
        if !aberta {
            abrirJanela(id: BarraMenusQuoka.janelaPrincipal)
        }
    }

    /// Pede um PDF e, se ele abrir de fato, roda a ação. Se o usuário cancelar, nada acontece.
    private func escolherPDF(depois acao: () -> Void) {
        mostrarJanela()
        let painel = NSOpenPanel()
        painel.allowedContentTypes = [.pdf]
        guard painel.runModal() == .OK, let arquivo = painel.url else { return }
        modelo.abrir(arquivo)
        guard modelo.url == arquivo else { return }
        acao()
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
