import SwiftUI
import AppKit

/// Abas de ferramentas abaixo da barra do topo. Cada botão repete um item da barra de menus
/// (QuokaApp.commands) e chama o mesmo método do modelo; a barra de menus continua completa.
enum AbaFerramentas: String, CaseIterable, Identifiable {
    case inicio = "Início"
    case anotar = "Anotar"
    case paginas = "Páginas"
    case converter = "Converter"
    case proteger = "Proteger"
    case ia = "IA"

    var id: Self { self }
}

struct BarraFerramentas: View {
    @EnvironmentObject var modelo: DocumentModel
    @AppStorage("abaFerramentas") private var aba: AbaFerramentas = .inicio

    private var semDocumento: Bool { modelo.document == nil }

    var body: some View {
        VStack(spacing: 0) {
            linhaAbas
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    switch aba {
                    case .inicio: inicio
                    case .anotar: anotar
                    case .paginas: paginas
                    case .converter: converter
                    case .proteger: proteger
                    case .ia: AbaIA(ia: modelo.ia)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
        }
        .background(.bar)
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

    @ViewBuilder private var inicio: some View {
        BotaoFerramenta("Abrir…", "folder") { modelo.abrirPainel() }
        BotaoFerramenta("Salvar", "square.and.arrow.down", desabilitado: semDocumento) { modelo.salvar() }
        Divider().frame(height: 32)
        BotaoFerramenta("Reduzir", "minus.magnifyingglass", desabilitado: semDocumento) { modelo.zoom(aumentar: false) }
        BotaoFerramenta("Ampliar", "plus.magnifyingglass", desabilitado: semDocumento) { modelo.zoom(aumentar: true) }
        BotaoFerramenta("Girar", "rotate.right", ajuda: "Gira só a página atual 90° para a direita",
                        desabilitado: semDocumento) { modelo.girarPagina() }
        Divider().frame(height: 32)
        BotaoFerramenta("Propriedades…", "info.circle", desabilitado: semDocumento) { modelo.propriedades = true }
    }

    @ViewBuilder private var anotar: some View {
        BotaoFerramenta("Destacar", "highlighter", ajuda: "Destaca em amarelo o texto selecionado (⌥⌘H)",
                        desabilitado: semDocumento) { modelo.marcarSelecao(.destaque, .amarelo) }
        BotaoFerramenta("Sublinhar", "underline", ajuda: "Sublinha o texto selecionado (⌥⌘U)",
                        desabilitado: semDocumento) { modelo.marcarSelecao(.sublinhado, .amarelo) }
        BotaoFerramenta("Nota…", "text.bubble", ajuda: "Cria uma nota adesiva na página atual (⌥⌘N)",
                        desabilitado: semDocumento) { modelo.pedirNota() }
        BotaoFerramenta(modelo.desenho.ativo ? "Sair" : "Desenhar",
                        modelo.desenho.ativo ? "pencil.tip.crop.circle.fill" : "pencil.tip.crop.circle",
                        ajuda: modelo.desenho.ativo ? "Volta à seleção de texto (V / Esc)" : "Desenho à mão livre sobre a página (D)",
                        ativo: modelo.desenho.ativo, desabilitado: semDocumento || modelo.organizando) {
            if modelo.desenho.ativo { modelo.sairDesenhar() } else { modelo.entrarDesenhar() }
        }
        Divider().frame(height: 32)
        BotaoFerramenta("Marcar…", "checkmark.seal", ajuda: "Números de página, marca d'água e carimbo (⇧⌘M)",
                        desabilitado: semDocumento) { modelo.marcando = true }
    }

    @ViewBuilder private var paginas: some View {
        BotaoFerramenta(modelo.organizando ? "Sair" : "Organizar", "square.grid.2x2",
                        ajuda: modelo.organizando ? "Volta à leitura do documento" : "Mostra as páginas em grade para reordenar",
                        ativo: modelo.organizando, desabilitado: semDocumento) { modelo.organizando.toggle() }
        Divider().frame(height: 32)
        BotaoFerramenta("Girar ←", "rotate.left", ajuda: "Gira as páginas selecionadas 90° para a esquerda (⌘[)",
                        desabilitado: semDocumento) { modelo.girarSelecionadas(-90) }
        BotaoFerramenta("Girar →", "rotate.right", ajuda: "Gira as páginas selecionadas 90° para a direita (⌘])",
                        desabilitado: semDocumento) { modelo.girarSelecionadas(90) }
        BotaoFerramenta("Duplicar", "square.on.square", ajuda: "Duplica as páginas selecionadas (⌘D)",
                        desabilitado: semDocumento) { modelo.duplicarSelecionadas() }
        BotaoFerramenta("Apagar", "trash", ajuda: "Apaga as páginas selecionadas (⌘⌫)",
                        desabilitado: semDocumento) { modelo.apagarSelecionadas() }
        Divider().frame(height: 32)
        BotaoFerramenta("Extrair…", "square.and.arrow.up", ajuda: "Salva as páginas selecionadas num PDF novo (⇧⌘E)",
                        desabilitado: semDocumento) { modelo.extrairSelecionadas() }
        MenuFerramenta("Inserir", "doc.badge.plus", desabilitado: semDocumento, opcoes: [
            ("Inserir PDF antes da seleção…", { modelo.inserirPDF(antes: true) }),
            ("Inserir PDF depois da seleção…", { modelo.inserirPDF(antes: false) }),
        ])
        BotaoFerramenta("Juntar…", "rectangle.stack", ajuda: "Junta vários PDFs num só arquivo") { modelo.juntando = true }
        MenuFerramenta("Dividir", "scissors", desabilitado: semDocumento, opcoes: [
            ("Por intervalos…", { modelo.dividirPorIntervalos() }),
            ("A cada N páginas…", { modelo.dividirACadaN() }),
            ("Por capítulos do sumário", { modelo.dividirPorCapitulos() }),
        ])
        BotaoFerramenta("Em branco…", "doc.badge.ellipsis", ajuda: "Procura e remove páginas em branco",
                        desabilitado: semDocumento) { modelo.removerPaginasEmBranco() }
    }

    @ViewBuilder private var converter: some View {
        BotaoFerramenta("OCR", "text.viewfinder", ajuda: "Reconhece o texto de páginas escaneadas para busca e seleção",
                        desabilitado: semDocumento || modelo.ocrProgresso != nil) { modelo.reconhecerTextoOCR() }
        BotaoFerramenta("Traduzir", "translate",
                        ajuda: CapacidadesApp.atuais.offlineTranslation ? "Traduz a seleção ou a página, sem sair do Mac" : "Requer macOS 15",
                        desabilitado: semDocumento || !CapacidadesApp.atuais.offlineTranslation) { modelo.traducaoVisivel.toggle() }
        Divider().frame(height: 32)
        BotaoFerramenta("Para imagens…", "photo.on.rectangle", ajuda: "Exporta cada página como arquivo de imagem",
                        desabilitado: semDocumento) { modelo.exportandoImagens = true }
        BotaoFerramenta("De imagens…", "doc.richtext", ajuda: "Cria um PDF novo a partir de imagens") { modelo.criandoPDFDeImagens = true }
        BotaoFerramenta("Extrair imagens…", "photo", ajuda: "Salva as imagens contidas no PDF",
                        desabilitado: semDocumento) { modelo.extrairImagensComPainel() }
        Divider().frame(height: 32)
        BotaoFerramenta("Comprimir…", "arrow.down.right.and.arrow.up.left", ajuda: "Reduz o tamanho do arquivo",
                        desabilitado: semDocumento) { modelo.comprimindo = true }
        BotaoFerramenta("Cores…", "paintpalette", ajuda: "Escala de cinza, contraste e outros ajustes de cor",
                        desabilitado: semDocumento) { modelo.ajustandoCores = true }
    }

    @ViewBuilder private var proteger: some View {
        BotaoFerramenta("Assinar…", "signature", ajuda: "Coloca uma assinatura desenhada ou de imagem (⌥⌘S)",
                        desabilitado: semDocumento) { modelo.assinando = true }
        BotaoFerramenta("Limpar formulário", "arrow.counterclockwise", ajuda: "Apaga o que foi preenchido nos campos",
                        desabilitado: semDocumento) { modelo.limparFormulario() }
        Divider().frame(height: 32)
        BotaoFerramenta("Senha…", "lock", ajuda: "Protege o PDF com senha e permissões (⌥⌘P)",
                        desabilitado: semDocumento) { modelo.protegendo = true }
        BotaoFerramenta("Remover senha…", "lock.open", desabilitado: semDocumento) { modelo.removerSenha() }
        BotaoFerramenta("Achatar…", "square.3.layers.3d.down.right",
                        ajuda: "Funde anotações e campos na página e salva uma cópia",
                        desabilitado: semDocumento) { modelo.achatarSalvandoComo() }
    }
}

/// Aba IA numa view própria para observar `ia.ocupado` e ligar o botão Parar.
private struct AbaIA: View {
    @EnvironmentObject var modelo: DocumentModel
    @ObservedObject var ia: ControladorIA

    var body: some View {
        BotaoFerramenta("Perguntar", "sparkles", ajuda: "Abre o painel para perguntar sobre o PDF (⌘J)") {
            modelo.painelIAVisivel.toggle()
        }
        BotaoFerramenta("Resumir", "text.alignleft", ajuda: "Resume o documento inteiro",
                        desabilitado: modelo.document == nil) { modelo.resumirIA(paginasSelecionadas: false) }
        BotaoFerramenta("Resumir seleção", "text.badge.checkmark", ajuda: "Resume só as páginas selecionadas",
                        desabilitado: modelo.document == nil) { modelo.resumirIA(paginasSelecionadas: true) }
        Divider().frame(height: 32)
        BotaoFerramenta("Parar", "stop.circle", ajuda: "Interrompe a resposta em andamento (⌘.)",
                        desabilitado: !ia.ocupado) { ia.parar() }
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

/// Botão com ícone em cima e rótulo embaixo. `ajuda` só quando o rótulo não explica o efeito;
/// `ativo` marca a ferramenta ligada (Desenhar, Organizar) com fundo, como o Ink do PDFgear.
private struct BotaoFerramenta: View {
    let titulo: String
    let simbolo: String
    let ajuda: String?
    let ativo: Bool
    let desabilitado: Bool
    let acao: () -> Void

    init(_ titulo: String, _ simbolo: String, ajuda: String? = nil, ativo: Bool = false,
         desabilitado: Bool = false, acao: @escaping () -> Void) {
        self.titulo = titulo
        self.simbolo = simbolo
        self.ajuda = ajuda
        self.ativo = ativo
        self.desabilitado = desabilitado
        self.acao = acao
    }

    var body: some View {
        Button(action: acao) {
            RotuloFerramenta(titulo: titulo, simbolo: simbolo)
                .background(ativo ? Color.primary.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.borderless)
        .disabled(desabilitado)
        .help(ajuda ?? "")
        .accessibilityAddTraits(ativo ? [.isSelected] : [])
    }
}

/// Botão que abre um NSMenu. O `Menu` do SwiftUI no macOS 13 achata o rótulo em linha,
/// e aqui o rótulo precisa ser igual ao dos outros botões (ícone em cima, texto embaixo).
private struct MenuFerramenta: View {
    let titulo: String
    let simbolo: String
    let desabilitado: Bool
    let opcoes: [(String, () -> Void)]

    init(_ titulo: String, _ simbolo: String, desabilitado: Bool = false, opcoes: [(String, () -> Void)]) {
        self.titulo = titulo
        self.simbolo = simbolo
        self.desabilitado = desabilitado
        self.opcoes = opcoes
    }

    var body: some View {
        BotaoFerramenta(titulo, simbolo, desabilitado: desabilitado) {
            let menu = NSMenu()
            for (nome, acao) in opcoes { menu.addItem(ItemComAcao(nome, acao)) }
            menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        }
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

private struct RotuloFerramenta: View {
    let titulo: String
    let simbolo: String

    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: simbolo)
                .font(.body)
                .frame(height: 18)
            Text(titulo)
                .font(.caption)
                .lineLimit(1)
        }
        .frame(minWidth: 52)
        .padding(.horizontal, 4)
        .padding(.vertical, 3)
        .contentShape(Rectangle())
    }
}
