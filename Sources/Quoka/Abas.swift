import SwiftUI
import AppKit
import QuokaCore

/// Abas de documentos, como no PDFgear: uma janela, uma aba por PDF, quantas forem precisas.
/// Decide onde cada arquivo abre: na aba que já o mostra, na aba vazia ou numa aba nova.
@MainActor
final class Abas: ObservableObject {
    static let compartilhadas = Abas()

    @Published private(set) var documentos: [DocumentModel] = [DocumentModel()]
    @Published private(set) var ativa = 0
    /// "Todos os abertos": uma conversa só, sobre todas as abas com PDF, que fica à vista ao trocar de aba.
    @Published var perguntarTodos = false
    let iaGeral = ControladorIA()
    /// Traz a janela de volta se foi fechada. Preenchido pela própria janela.
    var mostrarJanela: (() -> Void)?

    var ativo: DocumentModel { documentos[ativa] }

    /// Abas com PDF, a ativa primeiro, cada uma com um nome único para a citação "(Nome, p. N)".
    var abertos: [(nome: String, modelo: DocumentModel)] {
        let lista = [ativo] + documentos.filter { $0 !== ativo }
        let comPDF = lista.filter { $0.document != nil }
        return Array(zip(QuokaCore.Montagem.nomesUnicos(comPDF.map(\.titulo)), comPDF))
    }

    /// A conversa geral vale quando o usuário escolheu "Todos os abertos" e há mais de um PDF.
    var usarConversaGeral: Bool { perguntarTodos && abertos.count > 1 }

    /// Leva à página de um documento citado numa resposta sobre várias abas.
    func ir(paraDocumento nome: String, pagina: Int) {
        guard let alvo = abertos.first(where: { $0.nome == nome })?.modelo,
              let indice = documentos.firstIndex(where: { $0 === alvo }) else { return }
        ativa = indice
        alvo.painelIAVisivel = true
        DispatchQueue.main.async { alvo.ir(paraPagina: pagina - 1) }
    }

    // Atalhos estáticos para quem não tem a instância à mão (menus, Finder, Serviços).
    static var ativo: DocumentModel { compartilhadas.ativo }
    static var todos: [DocumentModel] { compartilhadas.documentos }

    static func abrir(_ arquivo: URL, origem: DocumentModel? = nil, depois acao: ((DocumentModel) -> Void)? = nil) {
        compartilhadas.abrir(arquivo, depois: acao)
    }

    /// Abrir… pelo painel do sistema.
    static func escolherEAbrir(depois acao: ((DocumentModel) -> Void)? = nil) {
        let painel = NSOpenPanel()
        painel.allowedContentTypes = [.pdf]
        painel.allowsMultipleSelection = true
        guard painel.runModal() == .OK else { return }
        for arquivo in painel.urls { abrir(arquivo, depois: acao) }
    }

    func abrir(_ arquivo: URL, depois acao: ((DocumentModel) -> Void)?) {
        trazerJanela()
        if let indice = documentos.firstIndex(where: { $0.url?.standardizedFileURL == arquivo.standardizedFileURL }) {
            ativa = indice
            acao?(ativo)
            return
        }
        if ativo.document == nil && !ativo.temAlteracoes {
            ativo.carregar(arquivo)
            if ativo.url == arquivo { acao?(ativo) }
            return
        }
        let novo = DocumentModel()
        novo.carregar(arquivo)
        guard novo.url == arquivo else {
            // Não abriu (senha cancelada, arquivo danificado): o aviso aparece na aba atual.
            if let aviso = novo.aviso { ativo.aviso = aviso }
            return
        }
        documentos.insert(novo, at: ativa + 1)
        ativa += 1
        acao?(novo)
    }

    func nova() {
        trazerJanela()
        documentos.insert(DocumentModel(), at: ativa + 1)
        ativa += 1
    }

    func selecionar(_ indice: Int) {
        guard documentos.indices.contains(indice) else { return }
        ativa = indice
    }

    /// ⌃⇥ e ⌃⇧⇥: passa para a aba seguinte ou anterior, dando a volta.
    func passar(_ passo: Int) {
        guard documentos.count > 1 else { return }
        ativa = (ativa + passo + documentos.count) % documentos.count
    }

    /// Fecha a aba depois de perguntar sobre o que não foi salvo. Sempre sobra uma aba, vazia se preciso.
    func fechar(_ indice: Int) {
        guard documentos.indices.contains(indice) else { return }
        ativa = indice
        guard documentos[indice].podeDescartarAlteracoes() else { return }
        documentos[indice].ia.parar()
        documentos.remove(at: indice)
        if documentos.isEmpty { documentos = [DocumentModel()] }
        ativa = min(indice, documentos.count - 1)
    }

    /// Antes de fechar a janela ou sair: pergunta aba por aba. Falso se o usuário cancelou.
    func podeFecharTudo() -> Bool {
        for (indice, modelo) in documentos.enumerated() where modelo.temAlteracoes {
            ativa = indice
            guard modelo.podeDescartarAlteracoes() else { return false }
        }
        return true
    }

    private func trazerJanela() {
        NSApp.activate(ignoringOtherApps: true)
        if !NSApp.windows.contains(where: { $0.isVisible && $0.canBecomeMain }) { mostrarJanela?() }
    }
}

/// Janela principal: barra de abas sempre visível em cima, e o documento da aba ativa embaixo.
struct JanelaPrincipal: View {
    @ObservedObject var abas: Abas
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            BarraAbas(abas: abas)
            // `.id` refaz a área do documento ao trocar de aba; o modelo guarda página e zoom.
            ContentView()
                .environmentObject(abas.ativo)
                .focusedSceneObject(abas.ativo)
                .id(ObjectIdentifier(abas.ativo))
        }
        .background(GuardaFechamento(podeFechar: { abas.podeFecharTudo() }).frame(width: 0, height: 0))
        .onAppear {
            abas.mostrarJanela = { [openWindow] in openWindow(id: BarraMenusQuoka.janelaPrincipal) }
        }
    }
}

private struct BarraAbas: View {
    @ObservedObject var abas: Abas

    var body: some View {
        HStack(spacing: 0) {
            ScrollViewReader { rolagem in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 1) {
                        ForEach(Array(abas.documentos.enumerated()), id: \.element.id) { indice, modelo in
                            AbaDocumento(modelo: modelo, ativa: indice == abas.ativa,
                                         selecionar: { abas.selecionar(indice) },
                                         fechar: { abas.fechar(indice) })
                                .id(modelo.id)
                        }
                    }
                    .padding(.horizontal, 6)
                }
                .onChange(of: abas.ativa) { _ in
                    withAnimation(.easeOut(duration: 0.15)) { rolagem.scrollTo(abas.ativo.id) }
                }
            }
            Button { abas.nova() } label: {
                Image(systemName: "plus").frame(width: 28, height: 28).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help("Abre uma aba vazia (⌘T)")
            .padding(.trailing, 6)
        }
        .frame(height: 34)
        .background(Color(nsColor: .underPageBackgroundColor))
        .overlay(alignment: .bottom) { Divider() }
    }
}

/// Uma aba: ícone, nome do arquivo, ponto quando há alterações e × para fechar (sempre na ativa, ao passar o mouse nas outras).
private struct AbaDocumento: View {
    @ObservedObject var modelo: DocumentModel
    let ativa: Bool
    let selecionar: () -> Void
    let fechar: () -> Void
    @State private var sobre = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: modelo.document == nil ? "doc" : "doc.text")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text(modelo.document == nil ? "Nova aba" : modelo.titulo)
                .font(.system(size: 12, weight: ativa ? .medium : .regular))
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(ativa ? .primary : .secondary)
            Spacer(minLength: 0)
            ZStack {
                if modelo.temAlteracoes && !sobre {
                    Circle().fill(Color.secondary).frame(width: 6, height: 6)
                        .accessibilityLabel("Alterações não salvas")
                } else if ativa || sobre {
                    Button(action: fechar) {
                        Image(systemName: "xmark").font(.system(size: 9, weight: .semibold))
                            .frame(width: 16, height: 16).contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .help("Fecha esta aba (⌘W)")
                }
            }
            .frame(width: 16, height: 16)
        }
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .frame(minWidth: 120, idealWidth: 180, maxWidth: 220, minHeight: 26)
        .background(fundo, in: RoundedRectangle(cornerRadius: Estilo.raioPequeno, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(perform: selecionar)
        .onHover { sobre = $0 }
        .help(modelo.url?.path ?? "Aba vazia")
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(ativa ? [.isSelected, .isButton] : .isButton)
        .contextMenu {
            Button("Fechar aba", action: fechar)
            if let url = modelo.url {
                Button("Mostrar no Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            }
        }
    }

    private var fundo: Color {
        if ativa { return Color(nsColor: .windowBackgroundColor) }
        return sobre ? Color.primary.opacity(0.06) : .clear
    }
}
