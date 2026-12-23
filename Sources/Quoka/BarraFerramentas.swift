import SwiftUI
import AppKit
import QuokaCore

/// Abas de ferramentas na barra de título (controle segmentado do macOS) e faixa de ferramentas logo abaixo,
/// como no Pages e no Keynote; a organização em abas vem do PDFgear. É o único lugar desses comandos:
/// a barra de menus guarda só os menus padrão do macOS (Arquivo, Editar), sem repetir as abas.
enum AbaFerramentas: String, CaseIterable, Identifiable {
    case inicio = "Início"
    case anotar = "Anotar"
    case assinar = "Preencher e assinar"
    case paginas = "Páginas"
    case converter = "Converter"
    case proteger = "Proteger"
    case ia = "IA"

    var id: Self { self }

    var simbolo: String {
        switch self {
        case .inicio: "house"
        case .anotar: "highlighter"
        case .assinar: "signature"
        case .paginas: "square.grid.2x2"
        case .converter: "arrow.triangle.2.circlepath"
        case .proteger: "lock"
        case .ia: "sparkle"
        }
    }

    /// Dica do segmento: o que a aba reúne.
    var ajuda: String {
        switch self {
        case .inicio: "Abrir, salvar, zoom e propriedades"
        case .anotar: "Destacar, sublinhar, notas e desenho"
        case .assinar: "Assinatura e campos de formulário"
        case .paginas: "Organizar, girar, juntar e dividir páginas"
        case .converter: "OCR, tradução, imagens e compressão"
        case .proteger: "Senha, permissões e achatar"
        case .ia: "Perguntar ao documento e resumir"
        }
    }
}

/// Um comando da barra. Com `opcoes`, o clique abre um menu em vez de rodar `acao`.
struct Comando: Identifiable {
    let titulo: String
    let simbolo: String
    var ajuda: String?
    var atalho: KeyboardShortcut?
    var ativo = false
    var desabilitado = false
    var opcoes: [(String, () -> Void)] = []
    var acao: () -> Void = {}

    var id: String { simbolo + titulo }

    /// Texto da dica: a explicação e, se houver, o atalho gerado do próprio KeyboardShortcut.
    var dica: String {
        [ajuda, atalho.map { "(\($0.texto))" }].compactMap { $0 }.joined(separator: " ")
    }
}

extension KeyboardShortcut {
    /// Atalho como o macOS mostra nos menus: modificadores na ordem ⌃⌥⇧⌘ e depois a tecla.
    var texto: String {
        var simbolos = ""
        if modifiers.contains(.control) { simbolos += "⌃" }
        if modifiers.contains(.option) { simbolos += "⌥" }
        if modifiers.contains(.shift) { simbolos += "⇧" }
        if modifiers.contains(.command) { simbolos += "⌘" }
        let tecla: String
        switch key {
        case .delete: tecla = "⌫"
        case .escape: tecla = "⎋"
        case .return: tecla = "↩"
        default: tecla = String(key.character).uppercased()
        }
        return simbolos + tecla
    }
}

struct BarraFerramentas: View {
    @EnvironmentObject var modelo: DocumentModel
    @ObservedObject var ia: ControladorIA
    @AppStorage("abaFerramentas") private var aba: AbaFerramentas = .inicio
    @AppStorage(TemaLeitura.chave) private var tema: TemaLeitura = .original

    var body: some View {
        // Janela larga: ícone e rótulo. Estreita: só ícones, com a dica no lugar do rótulo. Muito estreita: rola.
        ViewThatFits(in: .horizontal) {
            linha(rotulos: true)
            linha(rotulos: false)
            ScrollView(.horizontal, showsIndicators: false) { linha(rotulos: false) }
        }
        .frame(maxWidth: .infinity)
        .background(.bar)
        .background(atalhos)
        .toolbar { barraDaJanela }
    }

    private func linha(rotulos: Bool) -> some View {
        HStack(spacing: rotulos ? 2 : 4) {
            ForEach(Array(Comando.grupos(aba, modelo: modelo, ia: ia).enumerated()), id: \.offset) { indice, grupo in
                if indice > 0 { Divider().frame(height: rotulos ? 28 : 18).padding(.horizontal, 6) }
                ForEach(grupo) { BotaoFerramenta(comando: $0, rotulo: rotulos) }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, rotulos ? 3 : 4)
        .fixedSize()
    }

    /// Barra de título da janela: navegação à esquerda, abas no centro, tema e busca à direita.
    @ToolbarContentBuilder
    private var barraDaJanela: some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            Button { modelo.barraLateralVisivel.toggle() } label: { Label("Barra lateral", systemImage: "sidebar.left") }
                .help(modelo.barraLateralVisivel ? "Ocultar barra lateral" : "Mostrar barra lateral")
            Button { modelo.desfazer() } label: { Label("Desfazer", systemImage: "arrow.uturn.backward") }
                .help("Desfazer (⌘Z)")
                .disabled(modelo.document == nil)
            Button { modelo.refazer() } label: { Label("Refazer", systemImage: "arrow.uturn.forward") }
                .help("Refazer (⇧⌘Z)")
                .disabled(modelo.document == nil)
        }
        ToolbarItem(placement: .principal) {
            SeletorAbas(aba: $aba)
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Menu {
                Picker("Tema da página", selection: $tema) {
                    ForEach(TemaLeitura.allCases) { Label($0.rawValue, systemImage: $0.simbolo).tag($0) }
                }
                .pickerStyle(.inline)
            } label: {
                Label("Tema", systemImage: "circle.lefthalf.filled")
            }
            .help("Cor da página para ler: Original, Sépia ou Noite")
            Button { modelo.alternarBusca() } label: { Label("Buscar", systemImage: "magnifyingglass") }
                .help(modelo.buscaVisivel ? "Fechar busca (⌘F)" : "Buscar (⌘F)")
            // Como o inspetor do Pages: o painel lateral direito abre e fecha pelo canto da barra.
            Button { modelo.painelIAVisivel.toggle() } label: { Label("Perguntar ao documento", systemImage: "sidebar.trailing") }
                .help(modelo.painelIAVisivel ? "Esconder o painel de perguntas (⌘J)" : "Perguntar ao documento (⌘J)")
        }
    }

    /// Os atalhos valem em qualquer aba, não só na que está aberta: botões invisíveis com todos eles.
    private var atalhos: some View {
        ZStack {
            ForEach(AbaFerramentas.allCases) { item in
                ForEach(Comando.grupos(item, modelo: modelo, ia: ia).joined().filter { $0.atalho != nil }) { comando in
                    Button("", action: comando.acao)
                        .keyboardShortcut(comando.atalho!)
                        .disabled(comando.desabilitado)
                }
            }
        }
        .opacity(0)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }

}

extension Comando {
    /// Os comandos de cada aba, em grupos separados por divisória. Também alimenta a janela Atalhos de teclado.
    @MainActor static func grupos(_ aba: AbaFerramentas, modelo: DocumentModel, ia: ControladorIA) -> [[Comando]] {
        let semDocumento = modelo.document == nil
        switch aba {
        case .inicio:
            return [
                [Comando(titulo: "Abrir…", simbolo: "folder", acao: { modelo.abrirPainel() }),
                 Comando(titulo: "Salvar", simbolo: "square.and.arrow.down", desabilitado: semDocumento,
                         acao: { modelo.salvar() })],
                [Comando(titulo: "Reduzir", simbolo: "minus.magnifyingglass", atalho: KeyboardShortcut("-"),
                         desabilitado: semDocumento, acao: { modelo.zoom(aumentar: false) }),
                 Comando(titulo: "Ampliar", simbolo: "plus.magnifyingglass", atalho: KeyboardShortcut("+"),
                         desabilitado: semDocumento, acao: { modelo.zoom(aumentar: true) }),
                 Comando(titulo: "Girar", simbolo: "rotate.right", ajuda: "Gira só a página atual 90° para a direita",
                         desabilitado: semDocumento, acao: { modelo.girarPagina() })],
                [Comando(titulo: "Propriedades…", simbolo: "info.circle", desabilitado: semDocumento,
                         acao: { modelo.propriedades = true })],
            ]
        case .anotar:
            return [
                [Comando(titulo: "Destacar", simbolo: "highlighter", ajuda: "Destaca em amarelo o texto selecionado",
                         atalho: KeyboardShortcut("h", modifiers: [.command, .option]), desabilitado: semDocumento,
                         acao: { modelo.marcarSelecao(.destaque, .amarelo) }),
                 Comando(titulo: "Cor", simbolo: "paintbrush", ajuda: "Destaca o texto selecionado com outra cor",
                         desabilitado: semDocumento,
                         opcoes: CorAnotacao.allCases.map { cor in (cor.nome, { modelo.marcarSelecao(.destaque, cor) }) }),
                 Comando(titulo: "Sublinhar", simbolo: "underline", ajuda: "Sublinha o texto selecionado",
                         atalho: KeyboardShortcut("u", modifiers: [.command, .option]), desabilitado: semDocumento,
                         acao: { modelo.marcarSelecao(.sublinhado, .amarelo) }),
                 Comando(titulo: "Nota…", simbolo: "text.bubble", ajuda: "Cria uma nota adesiva na página atual",
                         atalho: KeyboardShortcut("n", modifiers: [.command, .option]), desabilitado: semDocumento,
                         acao: { modelo.pedirNota() }),
                 Comando(titulo: modelo.desenho.ativo ? "Sair" : "Desenhar",
                         simbolo: modelo.desenho.ativo ? "pencil.tip.crop.circle.fill" : "pencil.tip.crop.circle",
                         ajuda: modelo.desenho.ativo ? "Volta à seleção de texto (V / Esc)" : "Desenho à mão livre sobre a página (D)",
                         ativo: modelo.desenho.ativo, desabilitado: semDocumento || modelo.organizando,
                         acao: { if modelo.desenho.ativo { modelo.sairDesenhar() } else { modelo.entrarDesenhar() } })],
                [Comando(titulo: "Marcar…", simbolo: "checkmark.seal", ajuda: "Números de página, marca d'água e carimbo",
                         atalho: KeyboardShortcut("m", modifiers: [.command, .shift]), desabilitado: semDocumento,
                         acao: { modelo.marcando = true })],
            ]
        case .paginas:
            return [
                [Comando(titulo: modelo.organizando ? "Sair" : "Organizar", simbolo: "square.grid.2x2",
                         ajuda: modelo.organizando ? "Volta à leitura do documento" : "Mostra as páginas em grade para reordenar",
                         atalho: KeyboardShortcut("o", modifiers: [.command, .option]),
                         ativo: modelo.organizando, desabilitado: semDocumento, acao: { modelo.organizando.toggle() }),
                 Comando(titulo: "Selecionar todas", simbolo: "checklist", ajuda: "Seleciona todas as páginas",
                         atalho: KeyboardShortcut("a", modifiers: [.command, .option]), desabilitado: semDocumento,
                         acao: { modelo.selecao.selecionarTudo(total: modelo.totalPaginas) })],
                [Comando(titulo: "Girar ←", simbolo: "rotate.left", ajuda: "Gira as páginas selecionadas 90° para a esquerda",
                         atalho: KeyboardShortcut("["), desabilitado: semDocumento, acao: { modelo.girarSelecionadas(-90) }),
                 Comando(titulo: "Girar →", simbolo: "rotate.right", ajuda: "Gira as páginas selecionadas 90° para a direita",
                         atalho: KeyboardShortcut("]"), desabilitado: semDocumento, acao: { modelo.girarSelecionadas(90) }),
                 Comando(titulo: "Duplicar", simbolo: "square.on.square", ajuda: "Duplica as páginas selecionadas",
                         atalho: KeyboardShortcut("d"), desabilitado: semDocumento, acao: { modelo.duplicarSelecionadas() }),
                 Comando(titulo: "Apagar", simbolo: "trash", ajuda: "Apaga as páginas selecionadas",
                         atalho: KeyboardShortcut(.delete, modifiers: .command), desabilitado: semDocumento,
                         acao: { modelo.apagarSelecionadas() })],
                [Comando(titulo: "Extrair…", simbolo: "square.and.arrow.up", ajuda: "Salva as páginas selecionadas num PDF novo",
                         atalho: KeyboardShortcut("e", modifiers: [.command, .shift]), desabilitado: semDocumento,
                         acao: { modelo.extrairSelecionadas() }),
                 Comando(titulo: "Inserir", simbolo: "doc.badge.plus", desabilitado: semDocumento, opcoes: [
                     ("Inserir PDF antes da seleção…", { modelo.inserirPDF(antes: true) }),
                     ("Inserir PDF depois da seleção…", { modelo.inserirPDF(antes: false) }),
                 ]),
                 Comando(titulo: "Juntar…", simbolo: "rectangle.stack", ajuda: "Junta vários PDFs num só arquivo",
                         acao: { modelo.juntando = true }),
                 Comando(titulo: "Dividir", simbolo: "scissors", desabilitado: semDocumento, opcoes: [
                     ("Por intervalos…", { modelo.dividirPorIntervalos() }),
                     ("A cada N páginas…", { modelo.dividirACadaN() }),
                     ("Por capítulos do sumário", { modelo.dividirPorCapitulos() }),
                 ]),
                 Comando(titulo: "Em branco…", simbolo: "doc.badge.ellipsis", ajuda: "Procura e remove páginas em branco",
                         desabilitado: semDocumento, acao: { modelo.removerPaginasEmBranco() })],
            ]
        case .converter:
            let traduz = CapacidadesApp.atuais.offlineTranslation
            return [
                [Comando(titulo: "OCR", simbolo: "text.viewfinder", ajuda: "Reconhece o texto de páginas escaneadas para busca e seleção",
                         desabilitado: semDocumento || modelo.ocrProgresso != nil, acao: { modelo.reconhecerTextoOCR() }),
                 Comando(titulo: "Traduzir", simbolo: "translate",
                         ajuda: traduz ? "Traduz a seleção ou a página, sem sair do Mac" : "Requer macOS 15",
                         desabilitado: semDocumento || !traduz, acao: { modelo.traducaoVisivel.toggle() })],
                [Comando(titulo: "Para imagens…", simbolo: "photo.on.rectangle", ajuda: "Exporta cada página como arquivo de imagem",
                         desabilitado: semDocumento, acao: { modelo.exportandoImagens = true }),
                 Comando(titulo: "De imagens…", simbolo: "doc.richtext", ajuda: "Cria um PDF novo a partir de imagens",
                         acao: { modelo.criandoPDFDeImagens = true }),
                 Comando(titulo: "Extrair imagens…", simbolo: "photo", ajuda: "Salva as imagens contidas no PDF",
                         desabilitado: semDocumento, acao: { modelo.extrairImagensComPainel() })],
                [Comando(titulo: "Comprimir…", simbolo: "arrow.down.right.and.arrow.up.left", ajuda: "Reduz o tamanho do arquivo",
                         desabilitado: semDocumento, acao: { modelo.comprimindo = true }),
                 Comando(titulo: "Cores…", simbolo: "paintpalette", ajuda: "Escala de cinza, contraste e outros ajustes de cor",
                         desabilitado: semDocumento, acao: { modelo.ajustandoCores = true })],
            ]
        case .assinar:
            return [
                [Comando(titulo: "Assinar…", simbolo: "signature", ajuda: "Coloca uma assinatura desenhada ou de imagem",
                         atalho: KeyboardShortcut("s", modifiers: [.command, .option]), desabilitado: semDocumento,
                         acao: { modelo.assinando = true }),
                 Comando(titulo: "Detectar campos", simbolo: "rectangle.and.text.magnifyingglass",
                         ajuda: "Acha linhas, caixas e rótulos e cria campos para preencher",
                         desabilitado: semDocumento || modelo.ocrProgresso != nil,
                         acao: { modelo.detectarCamposFormulario() }),
                 Comando(titulo: "Limpar formulário", simbolo: "arrow.counterclockwise", ajuda: "Apaga o que foi preenchido nos campos",
                         desabilitado: semDocumento, acao: { modelo.limparFormulario() })],
            ]
        case .proteger:
            return [
                [Comando(titulo: "Senha…", simbolo: "lock", ajuda: "Protege o PDF com senha e permissões",
                         atalho: KeyboardShortcut("p", modifiers: [.command, .option]), desabilitado: semDocumento,
                         acao: { modelo.protegendo = true }),
                 Comando(titulo: "Remover senha…", simbolo: "lock.open", desabilitado: semDocumento,
                         acao: { modelo.removerSenha() }),
                 Comando(titulo: "Achatar…", simbolo: "square.3.layers.3d.down.right",
                         ajuda: "Funde anotações e campos na página e salva uma cópia",
                         desabilitado: semDocumento, acao: { modelo.achatarSalvandoComo() })],
            ]
        case .ia:
            return [
                [Comando(titulo: "Perguntar", simbolo: "text.bubble",
                         ajuda: modelo.painelIAVisivel ? "Esconde o painel de perguntas" : "Mostra o painel para perguntar sobre o PDF",
                         atalho: KeyboardShortcut("j"), ativo: modelo.painelIAVisivel, acao: { modelo.painelIAVisivel.toggle() }),
                 Comando(titulo: "Resumir", simbolo: "text.alignleft", ajuda: "Resume o documento inteiro",
                         desabilitado: semDocumento, acao: { modelo.resumirIA(paginasSelecionadas: false) }),
                 Comando(titulo: "Resumir seleção", simbolo: "text.badge.checkmark", ajuda: "Resume só as páginas selecionadas",
                         desabilitado: semDocumento, acao: { modelo.resumirIA(paginasSelecionadas: true) })],
                [Comando(titulo: "Parar", simbolo: "stop.circle", ajuda: "Interrompe a resposta em andamento",
                         atalho: KeyboardShortcut(".", modifiers: .command), desabilitado: !ia.ocupado,
                         acao: { ia.parar() })],
            ]
        }
    }
}

/// Controle segmentado do AppKit: no SwiftUI o segmentado mostra só o ícone quando recebe um Label,
/// e o nome de cada aba precisa aparecer ao lado do ícone.
private struct SeletorAbas: NSViewRepresentable {
    @Binding var aba: AbaFerramentas

    func makeCoordinator() -> Coordenador { Coordenador(aba: $aba) }

    func makeNSView(context: Context) -> NSSegmentedControl {
        let controle = NSSegmentedControl()
        controle.segmentCount = AbaFerramentas.allCases.count
        controle.trackingMode = .selectOne
        for (indice, item) in AbaFerramentas.allCases.enumerated() {
            // Símbolo no tamanho do rótulo (13 pt): sem isso, o padrão fica maior que o texto e os largos (assinatura) destoam.
            let simbolo = NSImage(systemSymbolName: item.simbolo, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 12, weight: .regular, scale: .medium))
            controle.setImage(simbolo, forSegment: indice)
            controle.setImageScaling(.scaleProportionallyDown, forSegment: indice)
            controle.setLabel(item.rawValue, forSegment: indice)
            controle.setToolTip(item.ajuda, forSegment: indice)
        }
        controle.setAccessibilityLabel("Ferramentas")
        controle.target = context.coordinator
        controle.action = #selector(Coordenador.mudou(_:))
        return controle
    }

    func updateNSView(_ controle: NSSegmentedControl, context: Context) {
        context.coordinator.aba = $aba
        controle.selectedSegment = AbaFerramentas.allCases.firstIndex(of: aba) ?? 0
    }

    final class Coordenador: NSObject {
        var aba: Binding<AbaFerramentas>
        init(aba: Binding<AbaFerramentas>) { self.aba = aba }

        @objc func mudou(_ controle: NSSegmentedControl) {
            aba.wrappedValue = AbaFerramentas.allCases[controle.selectedSegment]
        }
    }
}

/// Ícone em cima e rótulo embaixo, como os itens de barra do Pages e do Keynote. A ferramenta ligada (Desenhar,
/// Organizar) fica com o ícone na cor de destaque e fundo leve. Com opções, abre um NSMenu e mostra uma seta.
private struct BotaoFerramenta: View {
    let comando: Comando
    let rotulo: Bool

    var body: some View {
        Button(action: executar) {
            VStack(spacing: 2) {
                // Caixa fixa: símbolos largos e estreitos ficam no mesmo eixo e a linha de rótulos fica reta.
                Image(systemName: comando.simbolo)
                    .font(.system(size: 15, weight: .regular))
                    .imageScale(.medium)
                    .foregroundStyle(comando.ativo ? Color.accentColor : Color.primary)
                    .frame(minWidth: 24, minHeight: 20)
                    .overlay(alignment: .bottomTrailing) {
                        if !comando.opcoes.isEmpty {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 7, weight: .bold))
                                .foregroundStyle(.secondary)
                                .offset(x: 4, y: 1)
                        }
                    }
                if rotulo {
                    Text(comando.titulo)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(minWidth: rotulo ? 48 : 28, minHeight: 28)
            .padding(.horizontal, rotulo ? 4 : 2)
            .padding(.vertical, rotulo ? 2 : 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(EstiloFerramenta(ativo: comando.ativo))
        .disabled(comando.desabilitado)
        .help(comando.dica)
        .accessibilityAddTraits(comando.ativo ? [.isSelected] : [])
    }

    private func executar() {
        guard !comando.opcoes.isEmpty else { return comando.acao() }
        let menu = NSMenu()
        for (nome, acao) in comando.opcoes { menu.addItem(ItemComAcao(nome, acao)) }
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }
}

/// Fundo ao passar o mouse, mais escuro ao clicar, cor de destaque quando a ferramenta está ligada.
private struct EstiloFerramenta: ButtonStyle {
    let ativo: Bool
    @State private var sobre = false
    @Environment(\.isEnabled) private var habilitado

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(fundo(pressionado: configuration.isPressed), in: RoundedRectangle(cornerRadius: Estilo.raioPequeno, style: .continuous))
            .opacity(habilitado ? 1 : 0.4)
            .onHover { sobre = $0 }
    }

    private func fundo(pressionado: Bool) -> Color {
        guard habilitado else { return .clear }
        if pressionado { return Color.primary.opacity(0.14) }
        if ativo { return Color.accentColor.opacity(0.15) }
        return sobre ? Color.primary.opacity(0.07) : .clear
    }
}

private final class ItemComAcao: NSMenuItem {
    private let acao: () -> Void

    init(_ titulo: String, _ acao: @escaping () -> Void) {
        self.acao = acao
        super.init(title: titulo, action: #selector(executar), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    @objc private func executar() { acao() }
}
