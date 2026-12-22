import SwiftUI
import QuokaCore

/// Painel lateral "Perguntar ao PDF": conversa em bolhas, campo fixo no rodapé.
/// Citações "p. N" viram links que levam à página.
struct PainelIAView: View {
    @EnvironmentObject var modelo: DocumentModel
    @ObservedObject var ia: ControladorIA
    @State private var confirmandoNova = false
    @State private var copiado = false
    @State private var modoEscolhido: ModoIA = PreferenciasIA.modo
    @State private var boasVindasDispensada = PreferenciasIA.boasVindasChatGPTDispensada
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    private static let esquemaPagina = "quoka-pagina"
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
            selectorProvedor
            Divider()
            conversa
            if let aviso = ia.aviso {
                Label(aviso, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Divider()
            if let progresso = ia.progressoPreparacao {
                linhaProgresso(progresso)
            }
            if let chip = modelo.trechoPendenteIA {
                chipTrecho(chip)
            }
            if EstadoPainelIA.mostrarBoasVindasChatGPT(
                flagAtiva: RecursosIA.loginAssinatura,
                conectado: false,
                jaDispensada: boasVindasDispensada
            ) {
                cartaoBoasVindasChatGPT(email: "")
            }
            campo
            rodape
        }
        .padding(12)
        .frame(width: 320)
        .frame(maxHeight: .infinity)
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
            Text("Perguntar ao PDF").font(.headline)
            Spacer()
            Button { confirmandoNova = true } label: { Image(systemName: "plus.bubble") }
                .buttonStyle(.borderless)
                .help("Nova conversa")
                .accessibilityLabel("Nova conversa")
                .disabled(ia.conversa.vazia || ia.ocupado)
            Button { modelo.painelIAVisivel = false } label: { Image(systemName: "xmark") }
                .buttonStyle(.borderless)
                .help("Fechar painel (⌘J)")
                .accessibilityLabel("Fechar painel de IA")
        }
    }

    /// Um clique abre a lista; uma escolha troca o provedor da próxima pergunta.
    private var selectorProvedor: some View {
        let aviso = Privacidade.indicador(modo: modoEscolhido, usado: ia.usado)
        return HStack(spacing: 8) {
            Menu {
                ForEach(ModoIA.allCases, id: \.self) { modo in
                    Button(modo == modoEscolhido ? "✓ \(modo.nome)" : modo.nome) { escolher(modo) }
                }
                Divider()
                Button("ChatGPT (em breve)") {}.disabled(!RecursosIA.loginAssinatura)
                Button("Claude (em breve)") {}.disabled(!RecursosIA.loginAssinatura)
            } label: {
                Text(modoEscolhido.nome).font(.callout)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .disabled(ia.ocupado)
            .accessibilityLabel("Provedor de IA: \(modoEscolhido.nome)")
            .help(ia.ocupado ? "Espere a resposta terminar para trocar" : "Trocar provedor")
            Label(aviso.texto, systemImage: aviso.simbolo)
                .font(.caption)
                .foregroundStyle(aviso.saiDoMac ? Color.orange : Color.secondary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    private func escolher(_ modo: ModoIA) {
        modoEscolhido = modo
        PreferenciasIA.definirModo(modo)
    }

    /// Estado das contas de assinatura. Sem login real enquanto o ADR não for aprovado.
    private var cartoesAssinatura: some View {
        DisclosureGroup("Contas de assinatura") {
            VStack(alignment: .leading, spacing: 8) {
                cartao(nome: "ChatGPT", detalhe: "Use o seu plano ChatGPT, sem chave de API.")
                cartao(nome: "Claude", detalhe: "Use a sua assinatura Claude pelo Claude Code.")
                if !RecursosIA.loginAssinatura {
                    Text("Ainda não disponível. Falta aprovar a decisão técnica e os termos de uso do provedor.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 4)
        }
        .font(.caption)
    }

    private func cartao(nome: String, detalhe: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(nome).font(.callout.weight(.semibold))
            Text("Não conectado · \(detalhe)").font(.caption).foregroundStyle(.secondary)
            Button("Conectar") {}
                .controlSize(.small)
                .disabled(!RecursosIA.loginAssinatura)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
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
        VStack(alignment: .leading, spacing: 8) {
            Text("Pergunte algo sobre o documento ou peça um resumo. As respostas citam a página, como (p. 12); clique nela para ir até lá.")
                .foregroundStyle(.secondary)
            let lista = modelo.textoSelecionado().isEmpty ? Self.sugestoes : Self.sugestoesTrecho
            ForEach(lista, id: \.self) { texto in
                Button(texto) { sugerir(texto) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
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
                Text(eUsuario ? AttributedString(mensagem.texto) : Self.comLinks(mensagem.texto, total: modelo.totalPaginas))
                    .textSelection(.enabled)
                    .padding(9)
                    .background(
                        eUsuario ? Color.accentColor.opacity(0.18) : Color(nsColor: .controlBackgroundColor),
                        in: RoundedRectangle(cornerRadius: 10)
                    )
                if !eUsuario {
                    let citadas = Citacoes.paginas(mensagem.texto).filter { $0 >= 1 && $0 <= modelo.totalPaginas }
                    if !citadas.isEmpty {
                        botoesCitacoes(citadas)
                    }
                }
            }
            if !eUsuario && !mensagem.pendente && mensagem.id == ia.conversa.mensagens.last(where: { $0.papel == .assistente })?.id && mensagem.erro == nil && !mensagem.texto.isEmpty {
                Button { copiar(mensagem.texto) } label: {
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
            Text("A pensar…")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityLabel("A pensar")
    }

    private var campo: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("Conecte uma IA para perguntar", text: $ia.pergunta, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...4)
                .onSubmit { modelo.perguntarIA() }
                .disabled(ia.ocupado || modelo.document == nil)
                .accessibilityLabel("Pergunta")
            if ia.ocupado {
                Button { ia.parar() } label: {
                    Image(systemName: "stop.circle.fill").font(.title2)
                }
                .buttonStyle(.borderless)
                .keyboardShortcut(".", modifiers: .command)
                .help("Parar resposta (⌘.)")
                .accessibilityLabel("Parar")
            } else {
                Button { modelo.perguntarIA() } label: {
                    Image(systemName: "arrow.up.circle.fill").font(.title2)
                }
                .buttonStyle(.borderless)
                .disabled(modelo.document == nil || ia.pergunta.trimmingCharacters(in: .whitespaces).isEmpty)
                .help("Enviar (Enter)")
                .accessibilityLabel("Enviar")
            }
        }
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
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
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

    private func cartaoBoasVindasChatGPT(email: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(EstadoPainelIA.boasVindasChatGPT(email: email))
                .font(.caption)
            HStack(spacing: 12) {
                Button("Gerir uso") {}
                    .buttonStyle(.link)
                    .font(.caption)
                    .disabled(!RecursosIA.loginAssinatura)
                Button("Entendi") {
                    boasVindasDispensada = true
                    PreferenciasIA.boasVindasChatGPTDispensada = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }

    private func executarAcaoErro(_ acao: AcaoErroIA) {
        switch acao {
        case .preferencias, .gerirUso, .continuarChatGPT:
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        }
    }

    private var rodape: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let tipo = ia.usado {
                Text("Respondido por: \(tipo.nome)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let modeloAtivo = ia.modeloUsado {
                    Text("Modelo: \(modeloAtivo)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let linhaAssinatura = EstadoPainelIA.textoAssinatura(provedor: tipo) {
                    Text(linhaAssinatura)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if tipo.saiDoMac {
                    Label("O texto deste pedido saiu do Mac.", systemImage: "arrow.up.forward.app")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            cartoesAssinatura
            Button("Preferências de IA…") {
                NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
            }
            .buttonStyle(.link)
            .font(.caption)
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

    private func abrirPagina(_ url: URL) -> OpenURLAction.Result {
        guard url.scheme == Self.esquemaPagina,
              let numero = Int(url.absoluteString.replacingOccurrences(of: "\(Self.esquemaPagina):", with: "")),
              numero >= 1, numero <= modelo.totalPaginas else {
            return .systemAction
        }
        irParaPagina(numero)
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
