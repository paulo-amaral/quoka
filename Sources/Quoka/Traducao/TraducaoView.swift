import SwiftUI
import PDFKit
import Translation
import QuokaCore

/// Preenche o que o sistema oferece. Tradução offline exige macOS 15 ou mais novo.
enum CapacidadesApp {
    static var atuais: Capabilities {
        var capacidades = Capabilities()
        if #available(macOS 15.0, *) {
            capacidades.offlineTranslation = true
        }
        return capacidades
    }
}

/// Painel lateral de tradução. Traduz a seleção ou a página atual com o tradutor do sistema.
/// Nada sai do Mac: o sistema só baixa o idioma, e ele pede permissão antes.
@available(macOS 15.0, *)
struct TraducaoView: View {
    @EnvironmentObject var modelo: DocumentModel
    @State private var destino = Traducao.destino(codigo: nil)
    @State private var texto = ""
    @State private var resultado = ""
    @State private var pendente = ""
    @State private var configuracao: TranslationSession.Configuration?
    @State private var cortado = false
    @State private var aviso: String?
    /// Verdadeiro entre pedir a tradução e a resposta do sistema (inclui o download do idioma, se houver).
    @State private var traduzindo = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Traduzir").font(.headline)
                Spacer()
                Button { modelo.traducaoVisivel = false } label: { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
                    .help("Fechar tradução")
                    .accessibilityLabel("Fechar tradução")
            }

            Picker("Traduzir para", selection: $destino) {
                ForEach(IdiomaDestino.todos, id: \.codigo) { idioma in
                    Text(idioma.nome).tag(idioma)
                }
            }

            HStack {
                Button("Usar seleção") { texto = modelo.textoSelecionado() }
                Button("Usar página atual") { texto = modelo.textoPaginaAtual() }
            }
            .controlSize(.small)

            TextEditor(text: $texto)
                .font(.body)
                .frame(minHeight: 90)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(.quaternary))

            HStack(spacing: 8) {
                Button("Traduzir") { traduzir() }
                    .keyboardShortcut(.return, modifiers: [.command])
                    .disabled(Traducao.preparar(texto) == nil || traduzindo)
                if traduzindo {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("Traduzindo")
                }
            }

            if cortado {
                Text("O texto passou de \(Traducao.limite) caracteres. Só a parte inicial foi traduzida.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let aviso {
                Label(aviso, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.red)
            }

            if !resultado.isEmpty {
                Divider()
                ScrollView {
                    Text(resultado)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(12)
        .frame(width: 300)
        .onAppear {
            if texto.isEmpty { texto = modelo.textoSelecionado().isEmpty ? modelo.textoPaginaAtual() : modelo.textoSelecionado() }
        }
        .translationTask(configuracao) { sessao in
            let entrada = pendente
            do {
                let resposta = try await sessao.translate(entrada)
                await MainActor.run {
                    resultado = resposta.targetText
                    aviso = nil
                    traduzindo = false
                }
            } catch {
                await MainActor.run {
                    aviso = "Não consegui traduzir. Se o sistema pedir, autorize o download do idioma e tente de novo."
                    traduzindo = false
                }
            }
        }
    }

    private func traduzir() {
        guard let preparado = Traducao.preparar(texto) else { return }
        cortado = preparado.cortado
        aviso = nil
        traduzindo = true
        pendente = preparado.texto
        let alvo = Locale.Language(identifier: destino.codigo)
        if configuracao == nil {
            configuracao = TranslationSession.Configuration(source: nil, target: alvo)
        } else {
            configuracao?.invalidate()
        }
    }
}

extension DocumentModel {
    /// Texto selecionado no PDF, ou vazio.
    func textoSelecionado() -> String {
        pdfView?.currentSelection?.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    /// Texto da página atual. Usa o texto do OCR quando a página não tinha texto.
    func textoPaginaAtual() -> String {
        guard let pagina = document?.page(at: indicePagina) else { return "" }
        return OCR.textoParaIA(nativo: pagina.string ?? "", ocr: camadaOCR[indicePagina])
    }
}
