import SwiftUI
import PDFKit
import QuokaCore

/// Estado do documento aberto: página, busca, zoom, recentes. Fica no lado da interface.
@MainActor
final class DocumentModel: ObservableObject {
    enum AbaLateral: String, CaseIterable {
        case paginas = "Páginas"
        case sumario = "Sumário"
        case notas = "Notas"
    }

    struct ItemSumario: Identifiable {
        let id = UUID()
        let titulo: String
        let nivel: Int
        let destino: PDFDestination?
    }

    private static let chaveLeitura = "quoka.leitura"
    private static let chaveMarcadores = "quoka.marcadores"

    @Published var document: PDFDocument?
    @Published var url: URL?
    @Published var indicePagina = 0
    @Published private(set) var percentualZoom = 100
    @Published var sumario: [ItemSumario] = []
    @Published var apenasMarcadas = false
    @Published private(set) var cursor = CursorBusca(total: 0)
    @Published var barraLateralVisivel = true
    @Published var abaLateral: AbaLateral = .paginas
    @Published var anotacoes = Anotacoes()
    /// Nota aberta no editor (nova ou existente); nil quando o editor está fechado.
    @Published var notaEditada: EdicaoNota?
    @Published var buscaVisivel = false
    @Published var termoBusca = ""
    @Published var organizando = false
    @Published var selecao = SelecaoPaginas()
    @Published var alteracaoPaginas = false
    @Published var juntando = false
    @Published var listaJuntar: [URL] = []
    @Published var protegendo = false
    @Published var assinando = false
    @Published var marcando = false
    @Published var propriedades = false
    @Published var exportandoImagens = false
    @Published var criandoPDFDeImagens = false
    @Published var comprimindo = false
    @Published var ajustandoCores = false
    /// Assinatura em posicionamento sobre a página, antes de ser aplicada.
    @Published var colocando: ColocacaoAssinatura?
    /// Formulário preenchido ou assinatura aplicada: mudanças que entram no "•" e no ⌘S.
    @Published var alteracaoPdf = false
    @Published var painelIAVisivel = false
    @Published var trechoPendenteIA: TrechoSelecionadoIA?
    @Published var traducaoVisivel = false
    @Published var desenho = EstadoDesenho()
    let ia = ControladorIA()
    let armazem = ArmazemAssinaturas()
    /// Histórico geral (⌘Z): diz se a última operação foi de anotação, de páginas ou de objeto.
    @Published var operacoes = Historico<TipoOperacao>(limite: 100)
    /// Traços, apagamentos e assinaturas, na ordem em que entraram em `operacoes`.
    var historicoObjetos = Historico<AcaoDesenho>(limite: 100)
    /// Identifica a aba.
    let id = UUID()
    /// Zoom da vista, guardado para voltar igual quando a aba é reaberta.
    private var escalaVista: CGFloat?
    /// Estados anteriores do PDF, para desfazer edições de páginas.
    var historicoPaginas = Historico<Data>(limite: 20)

    /// Preenchido pela visualização PDF ao ser criada.
    weak var pdfView: PDFView?

    private var resultados: [PDFSelection] = []
    /// Página a restaurar ao abrir; enquanto não chega nela, ignora os avisos de troca de página do PDFKit.
    private var paginaAlvo: Int?
    /// Cada aviso volta ao título padrão; quem tem título próprio (OCR) define depois de setar `aviso`.
    @Published var aviso: String? {
        didSet { if aviso != oldValue { avisoTitulo = "Arquivo indisponível" } }
    }
    @Published var avisoTitulo = "Arquivo indisponível"
    var miniaturas: [Int: NSImage] = [:]
    /// Ligação entre cada anotação do modelo e o objeto PDFAnnotation no PDF.
    var mapa: [UUID: PDFAnnotation] = [:]
    /// Texto reconhecido pelo OCR, por índice de página (começa em 0). Some ao mudar ou abrir o documento.
    var camadaOCR: [Int: String] = [:]
    /// Progresso do OCR, de 0 a 1. Nil quando nenhum OCR está rodando.
    /// Progresso da leitura com o Vision: OCR ou detecção de campos. Um de cada vez, com o mesmo Cancelar.
    @Published var ocrProgresso: Double?
    @Published var tituloProgresso = "Reconhecendo texto…"
    var ocrTarefa: Task<Void, Never>?

    // Leitura (recentes, última página) e marcadores ficam só no UserDefaults: cada aba lê na hora e
    // grava logo depois, para uma aba não apagar o que outra acabou de gravar.
    private var leitura: Leitura { Self.ler(Leitura.self, chave: Self.chaveLeitura) ?? Leitura() }
    private var marcadores: MarcadoresPagina { Self.ler(MarcadoresPagina.self, chave: Self.chaveMarcadores) ?? MarcadoresPagina() }

    private static func ler<T: Decodable>(_ tipo: T.Type, chave: String) -> T? {
        UserDefaults.standard.data(forKey: chave).flatMap { try? JSONDecoder().decode(tipo, from: $0) }
    }

    private func mudarLeitura(_ mudar: (inout Leitura) -> Void) {
        var atual = leitura
        mudar(&atual)
        if let dados = try? JSONEncoder().encode(atual) { UserDefaults.standard.set(dados, forKey: Self.chaveLeitura) }
        objectWillChange.send()
    }

    private func mudarMarcadores(_ mudar: (inout MarcadoresPagina) -> Void) {
        var atual = marcadores
        mudar(&atual)
        if let dados = try? JSONEncoder().encode(atual) { UserDefaults.standard.set(dados, forKey: Self.chaveMarcadores) }
        objectWillChange.send()
    }

    /// Recentes sem precisar de uma janela aberta (ícone da barra de menus).
    static var recentesSalvos: [URL] {
        (ler(Leitura.self, chave: chaveLeitura) ?? Leitura()).caminhosRecentes.map { URL(fileURLWithPath: $0) }
    }

    var totalPaginas: Int { document?.pageCount ?? 0 }

    /// Há mudança que ainda não foi salva no PDF (anotações ou páginas).
    var temAlteracoes: Bool { anotacoes.naoSalvo || alteracaoPaginas || alteracaoPdf }

    var titulo: String { url?.deletingPathExtension().lastPathComponent ?? "Quoka" }

    var recentes: [URL] { Self.recentesSalvos }

    // MARK: Arquivo

    /// Abrir…: cada PDF escolhido vai para uma aba.
    func abrirPainel() { Abas.escolherEAbrir() }

    /// Abre o arquivo nesta aba, se ela está vazia, ou numa aba nova. `depois` roda quando o arquivo abriu.
    func abrir(_ arquivo: URL, depois acao: ((DocumentModel) -> Void)? = nil) {
        Abas.abrir(arquivo, depois: acao)
    }

    /// Volta ao arquivo salvo, descartando tudo o que mudou desde então.
    func reverter() {
        guard let arquivo = url, temAlteracoes else { return }
        let alerta = NSAlert()
        alerta.messageText = "Reverter ao último salvo?"
        alerta.informativeText = "Anotações, desenhos, assinaturas e mudanças de páginas feitos desde o último salvamento serão descartados."
        alerta.addButton(withTitle: "Reverter")
        alerta.addButton(withTitle: "Cancelar")
        alerta.buttons.first?.hasDestructiveAction = true
        guard alerta.runModal() == .alertFirstButtonReturn else { return }
        carregar(arquivo, perguntar: false)
    }

    /// Lê o arquivo neste modelo. Só `Abas` e `reverter` chamam: o resto passa por `abrir`.
    func carregar(_ arquivo: URL, perguntar: Bool = true) {
        if perguntar { guard podeDescartarAlteracoes() else { return } }
        let doc: PDFDocument
        switch ProtecaoPDF.abrir(arquivo) {
        case .cancelado:
            return
        case .aberto(let aberto):
            doc = aberto
        case .falhou:
            if leitura.caminhosRecentes.contains(arquivo.path) {
                mudarLeitura { $0.remover(arquivo.path) }
            }
            aviso = "Não foi possível abrir \"\(arquivo.lastPathComponent)\". O arquivo pode ter sido movido, apagado ou estar danificado."
            return
        }
        colocando = nil
        alteracaoPdf = false
        escalaVista = nil
        let pagina = max(0, min(leitura.ultimaPagina(de: arquivo.path), doc.pageCount - 1))
        paginaAlvo = pagina
        document = doc
        url = arquivo
        miniaturas = [:]
        mapa = [:]
        ocrTarefa?.cancel()
        ocrTarefa = nil
        ocrProgresso = nil
        camadaOCR = [:]
        operacoes.limpar()
        historicoPaginas.limpar()
        alteracaoPaginas = false
        selecao = SelecaoPaginas()
        organizando = false
        desenho.ativo = false
        historicoObjetos.limpar()
        carregarAnotacoesExistentes(doc)
        sumario = Self.itens(do: doc.outlineRoot, nivel: 0)
        fecharBusca()
        let caminhoDocumento = arquivo.path
        let protegido = doc.isEncrypted
        ia.restaurar(ArmazemConversas.carregar(chaveDocumento: caminhoDocumento, protegidoPorSenha: protegido))
        ia.aoAtualizarConversa = { [weak self] mensagens in
            guard let self, self.url?.path == caminhoDocumento else { return }
            ArmazemConversas.salvar(
                chaveDocumento: caminhoDocumento,
                mensagens: mensagens,
                protegidoPorSenha: self.document?.isEncrypted ?? protegido
            )
        }
        mudarLeitura { $0.abriu(arquivo.path) }

        pdfView?.document = doc
        pdfView?.autoScales = true
        indicePagina = pagina
        // O PDFKit troca de página de forma assíncrona: restaura depois e só então volta a gravar.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.document === doc else { return }
            if let p = doc.page(at: pagina) { self.pdfView?.go(to: p) }
            self.percentualZoom = Int(((self.pdfView?.scaleFactor ?? 1) * 100).rounded())
            DispatchQueue.main.async { [weak self] in
                if self?.document === doc { self?.paginaAlvo = nil }
            }
        }
    }

    static func limparRecentesSalvos() {
        var leitura = ler(Leitura.self, chave: chaveLeitura) ?? Leitura()
        leitura.limpar()
        if let dados = try? JSONEncoder().encode(leitura) { UserDefaults.standard.set(dados, forKey: chaveLeitura) }
    }

    /// A vista do PDF é refeita ao voltar para esta aba: devolve o documento, a página e o zoom.
    func reconectar(_ view: PDFView) {
        pdfView = view
        guard let doc = document else { return }
        let pagina = indicePagina
        // Sem zoom medido (aba aberta sem vista), a página se ajusta à janela.
        let escala = escalaVista
        paginaAlvo = pagina
        view.document = doc
        view.autoScales = escala == nil
        DispatchQueue.main.async { [weak self, weak view] in
            guard let self, let view, self.document === doc else { return }
            if let escala { view.scaleFactor = escala }
            if let p = doc.page(at: pagina) { view.go(to: p) }
            DispatchQueue.main.async { [weak self] in
                if self?.document === doc { self?.paginaAlvo = nil }
            }
        }
    }

    // MARK: Modo Desenhar (grupo 5)

    func entrarDesenhar() {
        guard document != nil, !organizando else { return }
        desenho.ativo = true
    }

    func sairDesenhar() {
        desenho.ativo = false
    }

    /// Traço, borracha ou assinatura: entra no mesmo ⌘Z das anotações e das páginas.
    func registrarObjeto(_ acao: AcaoDesenho) {
        historicoObjetos.registrar(acao)
        operacoes.registrar(.objeto)
        alteracaoPdf = true
    }

    /// Desfaz (`inverso`) ou refaz uma ação de objeto no PDF.
    func aplicarObjeto(_ acao: AcaoDesenho, inverso: Bool) {
        switch (acao, inverso) {
        case (.adicionado(let pagina, let anotacao), true), (.removido(let pagina, let anotacao), false):
            pagina.removeAnnotation(anotacao)
        case (.adicionado(let pagina, let anotacao), false), (.removido(let pagina, let anotacao), true):
            pagina.addAnnotation(anotacao)
        }
        alteracaoPdf = true
    }

    // MARK: Marcadores e exportação de notas (C1–C3)

    func estaMarcada(_ indice: Int) -> Bool {
        guard let caminho = url?.path else { return false }
        return marcadores.estaMarcada(caminho: caminho, pagina: indice)
    }

    func alternarMarcador(_ indice: Int) {
        guard let caminho = url?.path else { return }
        mudarMarcadores { $0.alternar(caminho: caminho, pagina: indice) }
    }

    var paginasMarcadasAtuais: [Int] {
        guard let caminho = url?.path else { return [] }
        return marcadores.paginasMarcadas(caminho: caminho).filter { $0 < totalPaginas }
    }

    func perguntarSobreAnotacao(_ anotacao: Anotacao) {
        let texto = anotacao.texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !texto.isEmpty else { return }
        trechoPendenteIA = TrechoSelecionadoIA(pagina: anotacao.pagina + 1, texto: texto)
        painelIAVisivel = true
    }

    func notasEmMarkdown() -> String {
        ExportacaoNotas.markdown(anotacoes: anotacoes.ordenadas, marcadas: paginasMarcadasAtuais)
    }

    func copiarNotasMarkdown() {
        let md = notasEmMarkdown()
        guard !md.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(md, forType: .string)
    }

    func salvarNotasMarkdown() {
        let md = notasEmMarkdown()
        guard !md.isEmpty else { return }
        let painel = NSSavePanel()
        painel.nameFieldStringValue = "\(titulo) - notas.md"
        painel.allowedContentTypes = [.plainText]
        guard painel.runModal() == .OK, let destino = painel.url else { return }
        try? md.write(to: destino, atomically: true, encoding: .utf8)
    }

    // MARK: Páginas

    func ir(paraPagina indice: Int) {
        guard let p = document?.page(at: indice) else { return }
        pdfView?.go(to: p)
        indicePagina = indice
    }

    func passo(_ delta: Int) {
        ir(paraPagina: min(max(indicePagina + delta, 0), totalPaginas - 1))
    }

    func ir(para destino: PDFDestination?) {
        guard let destino else { return }
        pdfView?.go(to: destino)
    }

    func digitouPagina(_ texto: String) {
        if let indice = CampoPagina.indice(de: texto, total: totalPaginas) {
            ir(paraPagina: indice)
        }
    }

    func miniatura(_ indice: Int) -> NSImage? {
        if let pronta = miniaturas[indice] { return pronta }
        guard let pagina = document?.page(at: indice) else { return nil }
        let imagem = pagina.thumbnail(of: NSSize(width: 120, height: 160), for: .mediaBox)
        miniaturas[indice] = imagem
        return imagem
    }

    /// Chamado quando a visualização troca de página (rolagem ou clique).
    func paginaMudou() {
        guard let doc = document, let pagina = pdfView?.currentPage else { return }
        let indice = doc.index(for: pagina)
        if let alvo = paginaAlvo {
            guard indice == alvo else { return }
            paginaAlvo = nil
        }
        indicePagina = indice
        if let caminho = url?.path {
            mudarLeitura { $0.guardouPagina(indice, de: caminho) }
        }
    }

    func escalaMudou() {
        guard let v = pdfView else { return }
        escalaVista = v.scaleFactor
        percentualZoom = Int((v.scaleFactor * 100).rounded())
    }

    // MARK: Zoom e giro

    func zoom(aumentar: Bool) {
        guard let v = pdfView, document != nil else { return }
        v.autoScales = false
        v.scaleFactor = DegrausZoom.ajustado(v.scaleFactor, aumentar: aumentar)
    }

    func girarPagina() {
        guard let pagina = pdfView?.currentPage else { return }
        pagina.rotation = (pagina.rotation + 90) % 360
        pdfView?.layoutDocumentView()
    }

    // MARK: Busca

    func alternarBusca() {
        if buscaVisivel { fecharBusca() } else { buscaVisivel = true }
    }

    func fecharBusca() {
        buscaVisivel = false
        resultados = []
        cursor = CursorBusca(total: 0)
        pdfView?.highlightedSelections = nil
        pdfView?.setCurrentSelection(nil, animate: false)
    }

    func buscar() {
        guard let doc = document, !termoBusca.isEmpty else {
            resultados = []
            cursor = CursorBusca(total: 0)
            pdfView?.highlightedSelections = nil
            pdfView?.setCurrentSelection(nil, animate: false)
            return
        }
        resultados = doc.findString(termoBusca, withOptions: .caseInsensitive)
        cursor = CursorBusca(total: resultados.count)
        pdfView?.highlightedSelections = resultados.isEmpty ? nil : resultados
        mostrarResultado()
    }

    func proximoResultado() {
        cursor.proximo()
        mostrarResultado()
    }

    func resultadoAnterior() {
        cursor.anterior()
        mostrarResultado()
    }

    private func mostrarResultado() {
        guard cursor.total > 0 else { return }
        let selecao = resultados[cursor.indice]
        pdfView?.setCurrentSelection(selecao, animate: true)
        pdfView?.go(to: selecao)
    }

    // MARK: Interno

    /// Registra o arquivo como recente e guarda a lista.
    func lembrarArquivo(_ arquivo: URL) {
        mudarLeitura { $0.abriu(arquivo.path) }
    }

    static func itens(do no: PDFOutline?, nivel: Int) -> [ItemSumario] {
        guard let no else { return [] }
        var lista: [ItemSumario] = []
        for i in 0..<no.numberOfChildren {
            guard let filho = no.child(at: i) else { continue }
            lista.append(ItemSumario(titulo: filho.label ?? "Sem título", nivel: nivel, destino: filho.destination))
            lista += itens(do: filho, nivel: nivel + 1)
        }
        return lista
    }
}
