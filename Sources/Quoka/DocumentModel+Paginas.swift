import SwiftUI
import PDFKit
import AppKit
import QuokaCore

/// Edição de páginas: apagar, mover, girar, duplicar, extrair, inserir, juntar, dividir e páginas em branco.
/// Cada mudança no documento passa por `editarPaginas`, que guarda o estado anterior para ⌘Z.
extension DocumentModel {
    // MARK: Base com desfazer

    /// Aplica uma edição no documento atual. `alterar` só deve mexer no PDF quando devolve verdadeiro.
    @discardableResult
    func editarPaginas(_ alterar: (PDFDocument) -> Bool) -> Bool {
        guard let doc = document, let antes = doc.dataRepresentation() else { return false }
        guard alterar(doc) else { return false }
        sincronizarAnotacoes(doc)
        historicoPaginas.registrar(antes)
        operacoes.registrar(.paginas)
        alteracaoPaginas = true
        depoisDeMudarPaginas(doc)
        return true
    }

    /// Volta o PDF a um estado guardado. As anotações são recarregadas do arquivo, e o histórico de anotações é zerado.
    func restaurarPaginas(_ dados: Data) {
        guard let novo = PDFDocument(data: dados) else {
            aviso = "Não consegui restaurar as páginas."
            return
        }
        document = novo
        sincronizarAnotacoes(novo)
        pdfView?.document = novo
        alteracaoPaginas = true
        depoisDeMudarPaginas(novo)
    }

    /// Depois de mexer nas páginas, o PDF é a fonte da verdade: as anotações são relidas dele
    /// (já nas páginas novas) e os passos de desfazer de anotações anteriores deixam de valer.
    private func sincronizarAnotacoes(_ doc: PDFDocument) {
        mapa = [:]
        anotacoes = Anotacoes()
        carregarAnotacoesExistentes(doc)
        // Traços e assinaturas apontam para objetos do PDF anterior: o PDF restaurado já os contém.
        historicoObjetos.limpar()
        operacoes.manter { $0 == .paginas }
    }

    private func depoisDeMudarPaginas(_ doc: PDFDocument) {
        miniaturas = [:]
        camadaOCR = [:]
        sumario = Self.itens(do: doc.outlineRoot, nivel: 0)
        indicePagina = min(indicePagina, max(doc.pageCount - 1, 0))
        selecao.ajustar(total: doc.pageCount)
        pdfView?.layoutDocumentView()
    }

    /// Páginas originais na ordem nova. Quando uma página aparece de novo, o app usa uma cópia.
    private func montar(_ paginas: [PDFPage], ordem: [Int]) -> [PDFPage] {
        var usadas = Set<Int>()
        var objetos: [PDFPage] = []
        for i in ordem where paginas.indices.contains(i) {
            if usadas.insert(i).inserted {
                objetos.append(paginas[i])
            } else if let copia = paginas[i].copy() as? PDFPage {
                objetos.append(copia)
            }
        }
        return objetos
    }

    /// Troca a sequência de páginas do documento pelos objetos dados (mantém anotações das páginas originais).
    private func aplicar(_ doc: PDFDocument, _ objetos: [PDFPage]) {
        while doc.pageCount > 0 { doc.removePage(at: doc.pageCount - 1) }
        for (n, pagina) in objetos.enumerated() { doc.insert(pagina, at: n) }
    }

    private func paginasAtuais(_ doc: PDFDocument) -> [PDFPage] {
        (0..<doc.pageCount).compactMap { doc.page(at: $0) }
    }

    /// Seleção atual, ou a página mostrada se nada estiver selecionado.
    private func alvo() -> Set<Int> {
        selecao.vazia ? [indicePagina] : selecao.indices
    }

    // MARK: Apagar, mover, girar, duplicar

    func apagarSelecionadas() {
        let alvo = alvo()
        editarPaginas { doc in
            let total = doc.pageCount
            let ordem = Paginas.apagar(Array(0..<total), posicoes: alvo)
            guard ordem.count < total else { return false }
            aplicar(doc, montar(paginasAtuais(doc), ordem: ordem))
            return true
        }
    }

    func duplicarSelecionadas() {
        let alvo = alvo()
        editarPaginas { doc in
            let ordem = Paginas.duplicar(Array(0..<doc.pageCount), posicoes: alvo)
            aplicar(doc, montar(paginasAtuais(doc), ordem: ordem))
            return true
        }
    }

    func girarSelecionadas(_ graus: Int) {
        let alvo = alvo()
        editarPaginas { doc in
            for i in alvo.sorted() {
                guard let pagina = doc.page(at: i) else { continue }
                pagina.rotation = ((pagina.rotation + graus) % 360 + 360) % 360
            }
            return true
        }
    }

    /// Move a seleção (ou a página arrastada, se estiver fora da seleção) para a lacuna indicada.
    func arrastar(origem: Int, para lacuna: Int) {
        let movidos: Set<Int> = selecao.indices.contains(origem) ? selecao.indices : [origem]
        editarPaginas { doc in
            let total = doc.pageCount
            let ordem = Paginas.mover(Array(0..<total), posicoes: movidos, para: lacuna)
            guard ordem != Array(0..<total) else { return false }
            aplicar(doc, montar(paginasAtuais(doc), ordem: ordem))
            let novas = Set(ordem.indices.filter { movidos.contains(ordem[$0]) })
            selecao.substituir(por: novas)
            return true
        }
    }

    // MARK: Extrair, inserir

    func extrairSelecionadas() {
        guard let doc = document, !selecao.vazia else {
            aviso = "Selecione ao menos uma página para extrair."
            return
        }
        let novo = documentoCom(selecao.ordenadas.compactMap { doc.page(at: $0) })
        let painel = NSSavePanel()
        painel.allowedContentTypes = [.pdf]
        painel.nameFieldStringValue = "\(titulo) (páginas extraídas).pdf"
        guard painel.runModal() == .OK, let destino = painel.url else { return }
        if !novo.write(to: destino) { aviso = "Não consegui salvar as páginas extraídas." }
    }

    /// Insere as páginas de outro PDF antes ou depois da seleção.
    func inserirPDF(antes: Bool) {
        let painel = NSOpenPanel()
        painel.allowedContentTypes = [.pdf]
        painel.allowsMultipleSelection = false
        guard painel.runModal() == .OK, let arquivo = painel.url, let outro = PDFDocument(url: arquivo) else { return }
        let novos = (0..<outro.pageCount).compactMap { outro.page(at: $0)?.copy() as? PDFPage }
        guard !novos.isEmpty else { return }
        let alvo = alvo()
        let lacuna = antes ? (Paginas.lacunaAntes(alvo) ?? 0) : (Paginas.lacunaDepois(alvo) ?? (totalPaginas))
        editarPaginas { doc in
            aplicar(doc, Paginas.inserir(paginasAtuais(doc), novos: novos, na: lacuna))
            return true
        }
    }

    // MARK: Juntar

    func escolherArquivosParaJuntar() {
        let painel = NSOpenPanel()
        painel.allowedContentTypes = [.pdf]
        painel.allowsMultipleSelection = true
        guard painel.runModal() == .OK else { return }
        listaJuntar += painel.urls
    }

    /// Gera um PDF novo com os arquivos da lista, na ordem da lista. O documento aberto não muda.
    func juntarArquivos() {
        let novo = PDFDocument()
        var total = 0
        for arquivo in listaJuntar {
            guard let outro = PDFDocument(url: arquivo) else {
                aviso = "Não consegui abrir \"\(arquivo.lastPathComponent)\". Ele foi deixado de fora."
                continue
            }
            for i in 0..<outro.pageCount {
                if let copia = outro.page(at: i)?.copy() as? PDFPage {
                    novo.insert(copia, at: total)
                    total += 1
                }
            }
        }
        guard total > 0 else {
            aviso = "Nenhuma página para juntar."
            return
        }
        let painel = NSSavePanel()
        painel.allowedContentTypes = [.pdf]
        painel.nameFieldStringValue = "PDF juntado.pdf"
        guard painel.runModal() == .OK, let destino = painel.url else { return }
        if novo.write(to: destino) {
            juntando = false
            listaJuntar = []
        } else {
            aviso = "Não consegui salvar o PDF juntado."
        }
    }

    // MARK: Dividir

    func dividirPorIntervalos() {
        guard let total = document?.pageCount, total > 0,
              let texto = pedirTexto("Dividir por intervalos",
                                     "Digite as páginas. Cada vírgula vira um arquivo, por exemplo: 1-3, 5, 8-10.",
                                     botao: "Dividir") else { return }
        do {
            let grupos = try IntervaloPaginas.grupos(texto, total: total)
            escreverPartes(grupos)
        } catch let erro as ErroIntervalo {
            aviso = erro.mensagem
        } catch {
            aviso = "Não consegui ler os intervalos."
        }
    }

    func dividirACadaN() {
        guard let total = document?.pageCount, total > 0,
              let texto = pedirTexto("Dividir a cada N páginas", "Quantas páginas cabem em cada arquivo?",
                                     padrao: "10", botao: "Dividir"),
              let n = Int(texto.trimmingCharacters(in: .whitespaces)) else {
            if document != nil { aviso = "Digite um número inteiro maior que zero." }
            return
        }
        do {
            escreverPartes(try PlanoDivisao.aCadaN(total: total, n: n))
        } catch {
            aviso = "Digite um número inteiro maior que zero."
        }
    }

    func dividirPorCapitulos() {
        guard let doc = document, let raiz = doc.outlineRoot else {
            aviso = "Este PDF não tem sumário para dividir por capítulos."
            return
        }
        var inicios: [Int] = []
        for i in 0..<raiz.numberOfChildren {
            if let pagina = raiz.child(at: i)?.destination?.page {
                inicios.append(doc.index(for: pagina))
            }
        }
        let grupos = PlanoDivisao.porCapitulos(inicios: inicios, total: doc.pageCount)
        guard !grupos.isEmpty else {
            aviso = "Não encontrei capítulos no sumário."
            return
        }
        escreverPartes(grupos)
    }

    /// Grava cada grupo de páginas num arquivo, na pasta que o usuário escolher.
    private func escreverPartes(_ grupos: [[Int]]) {
        guard let doc = document else { return }
        let painel = NSOpenPanel()
        painel.canChooseFiles = false
        painel.canChooseDirectories = true
        painel.canCreateDirectories = true
        painel.prompt = "Escolher pasta"
        guard painel.runModal() == .OK, let pasta = painel.url else { return }
        var erros = 0
        for (k, grupo) in grupos.enumerated() {
            let paginas = grupo.compactMap { doc.page(at: $0) }
            let parte = documentoCom(paginas)
            let nome = "\(titulo) - parte \(String(format: "%02d", k + 1)).pdf"
            if !parte.write(to: pasta.appendingPathComponent(nome)) { erros += 1 }
        }
        aviso = erros == 0
            ? "Criei \(grupos.count) arquivo(s) em \"\(pasta.lastPathComponent)\"."
            : "Não consegui gravar \(erros) de \(grupos.count) arquivo(s)."
    }

    // MARK: Páginas em branco

    func removerPaginasEmBranco() {
        guard let doc = document else { return }
        let brancas = paginasEmBranco(doc)
        guard !brancas.isEmpty else {
            aviso = "Nenhuma página em branco encontrada."
            return
        }
        guard confirmarRemocao(doc, brancas) else { return }
        editarPaginas { doc in
            let ordem = Paginas.apagar(Array(0..<doc.pageCount), posicoes: Set(brancas))
            guard ordem.count < doc.pageCount else {
                aviso = "Não é possível apagar todas as páginas."
                return false
            }
            aplicar(doc, montar(paginasAtuais(doc), ordem: ordem))
            return true
        }
    }

    private func paginasEmBranco(_ doc: PDFDocument) -> [Int] {
        (0..<doc.pageCount).filter { i in
            guard let pagina = doc.page(at: i) else { return false }
            let caracteres = (pagina.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines).count
            return DetectorBranco.ehEmBranco(caracteres: caracteres, proporcaoTinta: proporcaoTinta(pagina))
        }
    }

    /// Fração de pixels escuros de uma miniatura pequena da página (0 a 1).
    private func proporcaoTinta(_ pagina: PDFPage) -> Double {
        let largura = 120, altura = 160
        guard let contexto = CGContext(data: nil, width: largura, height: altura, bitsPerComponent: 8,
                                       bytesPerRow: largura, space: CGColorSpaceCreateDeviceGray(),
                                       bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let bytes = contexto.data else { return 1 }
        contexto.setFillColor(CGColor(gray: 1, alpha: 1))
        contexto.fill(CGRect(x: 0, y: 0, width: largura, height: altura))
        let caixa = pagina.bounds(for: .mediaBox)
        guard caixa.width > 0, caixa.height > 0 else { return 1 }
        contexto.saveGState()
        contexto.scaleBy(x: CGFloat(largura) / caixa.width, y: CGFloat(altura) / caixa.height)
        contexto.translateBy(x: -caixa.minX, y: -caixa.minY)
        pagina.draw(with: .mediaBox, to: contexto)
        contexto.restoreGState()
        let pixels = bytes.assumingMemoryBound(to: UInt8.self)
        var escuros = 0
        for i in 0..<(largura * altura) where pixels[i] < 200 { escuros += 1 }
        return Double(escuros) / Double(largura * altura)
    }

    /// Prévia: miniaturas das páginas encontradas, antes de apagar.
    private func confirmarRemocao(_ doc: PDFDocument, _ paginas: [Int]) -> Bool {
        let alerta = NSAlert()
        alerta.messageText = "Remover \(paginas.count) página(s) em branco?"
        alerta.informativeText = "Páginas: " + paginas.map { "\($0 + 1)" }.joined(separator: ", ") + ". Você pode desfazer com ⌘Z."
        alerta.addButton(withTitle: "Remover")
        alerta.addButton(withTitle: "Cancelar")
        let linha = NSStackView()
        linha.orientation = .horizontal
        linha.spacing = 8
        for i in paginas.prefix(6) {
            guard let pagina = doc.page(at: i) else { continue }
            let imagem = NSImageView(image: pagina.thumbnail(of: NSSize(width: 60, height: 80), for: .mediaBox))
            imagem.imageScaling = .scaleProportionallyUpOrDown
            imagem.wantsLayer = true
            imagem.layer?.borderWidth = 1
            imagem.layer?.borderColor = NSColor.separatorColor.cgColor
            linha.addArrangedSubview(imagem)
            imagem.widthAnchor.constraint(equalToConstant: 60).isActive = true
            imagem.heightAnchor.constraint(equalToConstant: 80).isActive = true
        }
        linha.frame = NSRect(x: 0, y: 0, width: 420, height: 80)
        alerta.accessoryView = linha
        return alerta.runModal() == .alertFirstButtonReturn
    }

    // MARK: Auxiliares

    /// Pergunta um texto curto com um campo. Devolve nil se o usuário cancelou.
    func pedirTexto(_ titulo: String, _ mensagem: String, padrao: String = "", botao: String) -> String? {
        let alerta = NSAlert()
        alerta.messageText = titulo
        alerta.informativeText = mensagem
        alerta.addButton(withTitle: botao)
        alerta.addButton(withTitle: "Cancelar")
        let campo = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        campo.stringValue = padrao
        alerta.accessoryView = campo
        alerta.window.initialFirstResponder = campo
        guard alerta.runModal() == .alertFirstButtonReturn else { return nil }
        return campo.stringValue
    }

    /// Novo PDF com cópias das páginas dadas.
    private func documentoCom(_ paginas: [PDFPage]) -> PDFDocument {
        let novo = PDFDocument()
        for (n, pagina) in paginas.enumerated() {
            if let copia = pagina.copy() as? PDFPage { novo.insert(copia, at: n) }
        }
        return novo
    }
}
