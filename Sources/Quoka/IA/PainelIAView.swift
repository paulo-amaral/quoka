import SwiftUI
import QuokaCore

/// Painel lateral "Perguntar ao documento", com controles do sistema, como um inspetor do Pages:
/// pergunta em fundo neutro, resposta em texto corrido, provedor num menu padrão. Citações "p. N" viram links.
struct PainelIAView: View {
    @EnvironmentObject var modelo: DocumentModel
    @ObservedObject var ia: ControladorIA
    @ObservedObject var abas: Abas
    @State private var confirmandoNova = false
    @State private var copiado = false
    @State private var modoEscolhido: ModoIA = PreferenciasIA.modo
    @FocusState private var campoFocado: Bool
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    private static let esquemaPagina = "quoka-pagina"
    private static let esquemaDocumento = "quoka-doc"

    private var varios: Bool { abas.usarConversaGeral }
    /// Nomes das abas citáveis, só quando a conversa é sobre várias.
    private var nomes: [String] { varios ? abas.abertos.map(\.nome) : [] }
    private static let sugestoes = [
        "Resumir o documento",
        "Quais são os pontos principais?",
        "Há prazos ou valores?",
    ]
    private static let sugestoesTrecho = [
        "Explicar em palavras simples",
        "Por que isto importa?",
        "Resumir este trecho",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            cabecalho
            conversa
            if let aviso = ia.aviso {
                Label(aviso, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let progresso = ia.progressoPreparacao {
                linhaProgresso(progresso)
            }
            if let chip = modelo.trechoPendenteIA {
                chipTrecho(chip)
            }
            if abas.abertos.count > 1 {
                escopo
            }
            campo
            rodape
        }
        .padding(12)
        .frame(width: 320)
        .frame(maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .environment(\.openURL, OpenURLAction { url in abrirPagina(url) })
        .alert("Começar nova conversa?", isPresented: $confirmandoNova) {
            Button("Cancelar", role: .cancel) {}
            Button("Apagar", role: .destructive) { ia.novaConversa() }
        } message: {
            Text("A conversa deste documento será apagada.")
        }
    }

    private var cabecalho: some View {
        HStack {
            Text(varios ? "Perguntar aos documentos" : "Perguntar ao documento")
                .font(.headline)
            Spacer()
            Button { confirmandoNova = true } label: { Image(systemName: "square.and.pencil").frame(width: 24, height: 24) }
                .buttonStyle(.borderless)
                .help("Apaga a conversa deste documento e começa outra")
                .accessibilityLabel("Nova conversa")
                .disabled(ia.conversa.vazia || ia.ocupado)
        }
    }

    /// Rodapé: provedor num menu padrão, ajustes, e uma linha só com para onde o texto vai e quem cobra.
    /// A cor laranja não é usada: o símbolo já diz que o texto sai do Mac.
    private var rodape: some View {
        let aviso = Privacidade.indicador(
            modo: modoEscolhido,
            usado: ia.usado,
            lmStudioLocal: Privacidade.ehLocalhost(PreferenciasIA.lmStudioEndereco),
            apiLocal: Privacidade.ehLocalhost(PreferenciasIA.apiEndereco)
        )
        let cobranca = EstadoPainelIA.textoCobranca(provedor: ia.usado, saiDoMac: ia.usadoSaiDoMac)
        let respondido = ia.usado.map { ["Respondido por \($0.nome)", ia.modeloUsado].compactMap { $0 }.joined(separator: ", modelo ") }
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Picker("Provedor", selection: Binding(get: { modoEscolhido }, set: { escolher($0) })) {
                    ForEach(ModoIA.allCases, id: \.self) { Text($0.nome).tag($0) }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .controlSize(.small)
                .fixedSize()
                .disabled(ia.ocupado)
                .help(ia.ocupado ? "Espere a resposta terminar para trocar" : "Quem responde à próxima pergunta")
                Spacer()
                Button { NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil) } label: {
                    Image(systemName: "gearshape").frame(width: 24, height: 24)
                }
                .buttonStyle(.borderless)
                .help("Contas, chaves e modelos de IA (⌘,)")
                .accessibilityLabel("Preferências de IA")
            }
            Label([aviso.texto, cobranca].compactMap { $0 }.joined(separator: " · "), systemImage: aviso.simbolo)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .help(respondido ?? aviso.texto)
            if modoEscolhido == .automatico, let respondido {
                Text(respondido)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    private func escolher(_ modo: ModoIA) {
        modoEscolhido = modo
        PreferenciasIA.definirModo(modo)
    }

    private var conversa: some View {
        ScrollViewReader { leitor in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if ia.conversa.vazia {
                        ajuda
                    }
                    ForEach(ia.conversa.mensagens) { mensagem in
                        bolha(mensagem).id(mensagem.id)
                    }
                    if ia.ocupado && (ia.conversa.mensagens.last?.texto.isEmpty ?? true) {
                        indicadorPensando.id("pensando")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: .infinity)
            .onChange(of: ia.conversa.mensagens.count) { _ in
                if let ultima = ia.conversa.mensagens.last?.id {
                    leitor.scrollTo(ultima, anchor: .bottom)
                }
            }
        }
    }

    private var ajuda: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(varios
                 ? "Pergunte sobre os \(abas.abertos.count) PDFs abertos. As respostas citam o documento e a página, como (Contrato, p. 3); clique para ir até lá."
                 : "As respostas citam a página, como (p. 12). Clique na citação para ir até ela.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.bottom, 4)
            let lista = modelo.textoSelecionado().isEmpty ? Self.sugestoes : Self.sugestoesTrecho
            ForEach(lista, id: \.self) { texto in
                Button { sugerir(texto) } label: {
                    Text(texto).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.link)
                .disabled(modelo.document == nil || ia.ocupado)
            }
        }
    }

    @ViewBuilder
    private func bolha(_ mensagem: MensagemIA) -> some View {
        let eUsuario = mensagem.papel == .usuario
        VStack(alignment: eUsuario ? .trailing : .leading, spacing: 4) {
            if let erro = mensagem.erro {
                let acao = mensagem.acaoErro ?? .preferencias
                Label(erro, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.primary)
                Button(acao.titulo) { executarAcaoErro(acao) }
                    .buttonStyle(.link)
                    .font(.caption)
            } else if !mensagem.texto.isEmpty {
                if eUsuario {
                    Text(mensagem.texto)
                        .textSelection(.enabled)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: Estilo.raio, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Estilo.raio, style: .continuous).strokeBorder(Color(nsColor: .separatorColor)))
                        .padding(.leading, 32)
                } else {
                    Text(Self.comLinks(mensagem.texto, total: modelo.totalPaginas, documentos: nomes))
                        .textSelection(.enabled)
                        .lineSpacing(3)
                }
                if !eUsuario {
                    let citadas = Citacoes.paginas(mensagem.texto).filter { $0 >= 1 && $0 <= modelo.totalPaginas }
                    if !citadas.isEmpty {
                        botoesCitacoes(citadas)
                    }
                }
            }
            if !eUsuario && !mensagem.pendente && mensagem.id == ia.conversa.mensagens.last(where: { $0.papel == .assistente })?.id && mensagem.erro == nil && !mensagem.texto.isEmpty {
                Button { copiar(TextoResposta.semMarkdown(mensagem.texto)) } label: {
                    Label(copiado ? "Copiado" : "Copiar resposta", systemImage: copiado ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .frame(minHeight: 24)
            }
        }
        .frame(maxWidth: .infinity, alignment: eUsuario ? .trailing : .leading)
        .accessibilityElement(children: .combine)
    }

    private var indicadorPensando: some View {
        HStack(spacing: 6) {
            if reduzirMovimento {
                Image(systemName: "ellipsis").foregroundStyle(.secondary)
            } else {
                ProgressView().controlSize(.small)
            }
            Text("Respondendo…")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityLabel("Respondendo")
    }

    private var campo: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField(varios ? "Pergunte sobre os PDFs abertos…" : "Pergunte sobre este documento…", text: $ia.pergunta, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(2...5)
                .focused($campoFocado)
                .onSubmit { modelo.perguntarIA() }
                .disabled(ia.ocupado || modelo.document == nil)
                .accessibilityLabel("Pergunta")
            if ia.ocupado {
                Button { ia.parar() } label: { Image(systemName: "stop.circle.fill").font(.title2) }
                .buttonStyle(.borderless)
                .keyboardShortcut(".", modifiers: .command)
                .help("Parar resposta (⌘.)")
                .accessibilityLabel("Parar")
            } else {
                Button { modelo.perguntarIA() } label: { Image(systemName: "arrow.up.circle.fill").font(.title2) }
                .buttonStyle(.borderless)
                .disabled(modelo.document == nil || ia.pergunta.trimmingCharacters(in: .whitespaces).isEmpty)
                .help("Enviar (Enter)")
                .accessibilityLabel("Enviar")
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 4)
        .padding(.vertical, 5)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: Estilo.raio, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Estilo.raio, style: .continuous)
                .strokeBorder(campoFocado ? Color.accentColor : Color(nsColor: .separatorColor))
        )
        .onTapGesture { campoFocado = true }
    }

    private func botoesCitacoes(_ paginas: [Int]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(paginas, id: \.self) { numero in
                    Button("p. \(numero)") { irParaPagina(numero) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .frame(minWidth: 24, minHeight: 24)
                        .accessibilityLabel("Ir para a página \(numero)")
                }
            }
        }
    }

    private func chipTrecho(_ chip: TrechoSelecionadoIA) -> some View {
        HStack(spacing: 6) {
            Text(chip.textoChip)
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            Button {
                modelo.trechoPendenteIA = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2)
                    .frame(minWidth: 24, minHeight: 24)
            }
            .buttonStyle(.borderless)
            .help("Perguntar sobre o documento inteiro")
            .accessibilityLabel("Remover trecho selecionado")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: Estilo.raio, style: .continuous))
    }

    private func linhaProgresso(_ progresso: ControladorIA.ProgressoPreparacao) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(EstadoPainelIA.textoProgresso(atual: progresso.atual, total: progresso.total))
                .font(.caption)
                .foregroundStyle(.secondary)
            ProgressView(value: Double(progresso.atual), total: Double(max(1, progresso.total)))
                .progressViewStyle(.linear)
        }
    }

    private func executarAcaoErro(_ acao: AcaoErroIA) {
        switch acao {
        case .preferencias:
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        }
    }

    private func sugerir(_ texto: String) {
        if texto == "Resumir o documento" {
            modelo.resumirIA(paginasSelecionadas: false)
        } else if Self.sugestoesTrecho.contains(texto) {
            let pedido = texto == "Resumir este trecho" ? "Resuma este trecho em poucas frases" : texto
            modelo.perguntarSobreSelecao(pedido)
        } else {
            ia.pergunta = texto
            modelo.perguntarIA()
        }
    }

    private func copiar(_ texto: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(texto, forType: .string)
        copiado = true
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            copiado = false
        }
    }

    private func irParaPagina(_ numero: Int) {
        guard numero >= 1, numero <= modelo.totalPaginas else { return }
        modelo.ir(paraPagina: numero - 1)
        if let pdfView = modelo.pdfView {
            pdfView.window?.makeFirstResponder(pdfView)
        }
    }

    /// Este documento ou todas as abas com PDF. A conversa de cada escolha fica guardada à parte.
    private var escopo: some View {
        Picker("Perguntar sobre", selection: $abas.perguntarTodos) {
            Text("Este documento").tag(false)
            Text("Todos os abertos (\(abas.abertos.count))").tag(true)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
        .disabled(ia.ocupado)
        .help("Pergunta só sobre esta aba ou sobre todos os PDFs abertos de uma vez")
    }

    private func abrirPagina(_ url: URL) -> OpenURLAction.Result {
        if url.scheme == Self.esquemaDocumento,
           let partes = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let numero = Int(partes.fragment ?? "") {
            abas.ir(paraDocumento: partes.path, pagina: numero)
            return .handled
        }
        guard url.scheme == Self.esquemaPagina,
              let numero = Int(url.absoluteString.replacingOccurrences(of: "\(Self.esquemaPagina):", with: "")),
              numero >= 1, numero <= modelo.totalPaginas else {
            return .systemAction
        }
        irParaPagina(numero)
        return .handled
    }

    /// Tira o Markdown que sobrou e transforma "p. 12" e "(Contrato, p. 3)" em links.
    static func comLinks(_ texto: String, total: Int, documentos: [String] = []) -> AttributedString {
        var saida = AttributedString()
        for segmento in Citacoes.segmentos(TextoResposta.semMarkdown(texto), documentos: documentos) {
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
            case .paginaDe(let documento, let numero):
                var partes = URLComponents()
                partes.scheme = esquemaDocumento
                partes.path = documento
                partes.fragment = "\(numero)"
                var link = AttributedString("\(documento), p. \(numero)")
                link.link = partes.url
                saida.append(link)
            }
        }
        return saida
    }
}
