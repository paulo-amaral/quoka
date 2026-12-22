import SwiftUI
import AppKit
import QuokaCore

/// Abas de ferramentas no topo da janela, no estilo do PDFgear. É o único lugar desses comandos:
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

    var body: some View {
        VStack(spacing: 0) {
            linhaAbas
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(Array(Comando.grupos(aba, modelo: modelo, ia: ia).enumerated()), id: \.offset) { indice, grupo in
                        if indice > 0 { Divider().frame(height: 32) }
                        ForEach(grupo) { BotaoFerramenta(comando: $0) }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
        }
        .background(.bar)
        .background(atalhos)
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

    /// Linha de cima: barra lateral, desfazer/refazer, abas em texto sublinhadas e busca à direita.
    private var linhaAbas: some View {
        HStack(spacing: 4) {
            BotaoIcone("sidebar.left", rotulo: "Barra lateral",
                       ajuda: modelo.barraLateralVisivel ? "Ocultar barra lateral" : "Mostrar barra lateral") {
                modelo.barraLateralVisivel.toggle()
            }
            BotaoIcone("arrow.uturn.backward", rotulo: "Desfazer", ajuda: "Desfazer (⌘Z)", desabilitado: semDocumento) {
                modelo.desfazer()
            }
            BotaoIcone("arrow.uturn.forward", rotulo: "Refazer", ajuda: "Refazer (⇧⌘Z)", desabilitado: semDocumento) {
                modelo.refazer()
            }
            ForEach(AbaFerramentas.allCases) { item in
                AbaTexto(titulo: item.rawValue, selecionada: item == aba) { aba = item }
            }
            .padding(.leading, 8)
            Spacer()
            BotaoIcone("magnifyingglass", rotulo: "Buscar", ajuda: "Buscar (⌘F)") { modelo.alternarBusca() }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
    }

    private var semDocumento: Bool { modelo.document == nil }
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
                [Comando(titulo: "Perguntar", simbolo: "sparkles", ajuda: "Abre o painel para perguntar sobre o PDF",
                         atalho: KeyboardShortcut("j"), acao: { modelo.painelIAVisivel.toggle() }),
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

/// Aba em texto; a selecionada fica na cor de destaque e sublinhada, como no PDFgear.
private struct AbaTexto: View {
    let titulo: String
    let selecionada: Bool
    let acao: () -> Void

    var body: some View {
        Button(action: acao) {
            Text(titulo)
                .font(.callout.weight(selecionada ? .semibold : .regular))
                .foregroundStyle(selecionada ? Color.accentColor : Color.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .overlay(alignment: .bottom) {
                    if selecionada {
                        Rectangle().fill(Color.accentColor).frame(height: 2)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selecionada ? [.isSelected] : [])
    }
}

/// Botão só com ícone da linha das abas; o rótulo vai para o VoiceOver.
private struct BotaoIcone: View {
    let simbolo: String
    let rotulo: String
    let ajuda: String
    let desabilitado: Bool
    let acao: () -> Void

    init(_ simbolo: String, rotulo: String, ajuda: String, desabilitado: Bool = false, acao: @escaping () -> Void) {
        self.simbolo = simbolo
        self.rotulo = rotulo
        self.ajuda = ajuda
        self.desabilitado = desabilitado
        self.acao = acao
    }

    var body: some View {
        Button(action: acao) {
            Image(systemName: simbolo)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(desabilitado)
        .help(ajuda)
        .accessibilityLabel(rotulo)
    }
}

/// Ícone em cima e rótulo embaixo; a ferramenta ligada (Desenhar, Organizar) ganha fundo, como o Ink do PDFgear.
/// Com opções, abre um NSMenu: o `Menu` do SwiftUI no macOS 13 achata o rótulo em linha.
private struct BotaoFerramenta: View {
    let comando: Comando

    var body: some View {
        Button(action: executar) {
            VStack(spacing: 2) {
                Image(systemName: comando.simbolo)
                    .font(.body)
                    .frame(height: 18)
                Text(comando.titulo)
                    .font(.caption)
                    .lineLimit(1)
            }
            .frame(minWidth: 52)
            .padding(.horizontal, 4)
            .padding(.vertical, 3)
            .background(comando.ativo ? Color.primary.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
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
