import SwiftUI
import QuokaCore

/// Painel lateral "Perguntar ao PDF". Citações "p. N" viram links que levam à página.
struct PainelIAView: View {
    @EnvironmentObject var modelo: DocumentModel
    @ObservedObject var ia: ControladorIA

    private static let esquemaPagina = "quoka-pagina"

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Perguntar ao PDF").font(.headline)
                Spacer()
                Button { modelo.painelIAVisivel = false } label: { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
                    .help("Fechar painel (⌘J)")
                    .accessibilityLabel("Fechar painel de IA")
            }

            TextField("Ex.: qual é o prazo de entrega?", text: $ia.pergunta, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...4)
                .onSubmit { modelo.perguntarIA() }
                .disabled(ia.ocupado || modelo.document == nil)

            HStack {
                Button("Perguntar") { modelo.perguntarIA() }
                    .disabled(ia.ocupado || modelo.document == nil)
                Menu("Resumir") {
                    Button("Resumir documento") { modelo.resumirIA(paginasSelecionadas: false) }
                    Button("Resumir páginas selecionadas") { modelo.resumirIA(paginasSelecionadas: true) }
                }
                .disabled(ia.ocupado || modelo.document == nil)
                Spacer()
                if ia.ocupado {
                    ProgressView().controlSize(.small)
                    Button("Parar") { ia.parar() }
                        .keyboardShortcut(".", modifiers: .command)
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if let aviso = ia.aviso {
                        Text(aviso)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if !ia.resposta.isEmpty {
                        Text(Self.comLinks(ia.resposta, total: modelo.totalPaginas))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if ia.resposta.isEmpty && ia.aviso == nil && !ia.ocupado {
                        Text("Pergunte algo sobre o documento ou peça um resumo. As respostas citam a página, como (p. 12); clique nela para ir até lá.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxHeight: .infinity)

            Divider()
            rodape
        }
        .padding(12)
        .frame(width: 320)
        .frame(maxHeight: .infinity)
        .environment(\.openURL, OpenURLAction { url in abrirPagina(url) })
    }

    private var rodape: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let tipo = ia.usado {
                Text("Respondido por: \(tipo.nome)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if tipo.saiDoMac {
                    Text("O texto deste pedido saiu do Mac.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            Button("Preferências de IA…") {
                NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
            }
            .buttonStyle(.link)
            .font(.caption)
        }
    }

    private func abrirPagina(_ url: URL) -> OpenURLAction.Result {
        guard url.scheme == Self.esquemaPagina,
              let numero = Int(url.absoluteString.replacingOccurrences(of: "\(Self.esquemaPagina):", with: "")),
              numero >= 1, numero <= modelo.totalPaginas else {
            return .systemAction
        }
        modelo.ir(paraPagina: numero - 1)
        return .handled
    }

    /// Transforma "p. 12" da resposta em link. Texto comum continua igual.
    static func comLinks(_ texto: String, total: Int) -> AttributedString {
        var saida = AttributedString()
        for segmento in Citacoes.segmentos(texto) {
            switch segmento {
            case .texto(let trecho):
                saida.append(AttributedString(trecho))
            case .pagina(let numero):
                guard numero >= 1, numero <= total else {
                    saida.append(AttributedString("p. \(numero) (página inexistente)"))
                    continue
                }
                var link = AttributedString("p. \(numero)")
                link.link = URL(string: "\(esquemaPagina):\(numero)")
                saida.append(link)
            }
        }
        return saida
    }

}
