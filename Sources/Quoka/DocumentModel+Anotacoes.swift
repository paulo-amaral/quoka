import SwiftUI
import PDFKit
import AppKit
import QuokaCore

/// Anotações do documento: criar, apagar, desfazer, salvar e carregar as que já existem no PDF.
extension DocumentModel {
    // MARK: Criar

    /// Destaca ou sublinha o texto selecionado, uma anotação por linha.
    func marcarSelecao(_ tipo: TipoAnotacao, _ cor: CorAnotacao) {
        guard let doc = document, let selecao = pdfView?.currentSelection else {
            aviso = "Selecione um texto no documento primeiro."
            return
        }
        var criadas = 0
        for linha in selecao.selectionsByLine() {
            let texto = linha.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            for pagina in linha.pages {
                let limites = linha.bounds(for: pagina)
                guard limites.width > 0, limites.height > 0,
                      let r = retanguloNormalizado(limites, pagina: pagina) else { continue }
                incluir(Anotacao(tipo: tipo, cor: cor, pagina: doc.index(for: pagina), texto: texto, retangulo: r))
                criadas += 1
            }
        }
        pdfView?.setCurrentSelection(nil, animate: false)
        if criadas == 0 { aviso = "Não consegui localizar o texto selecionado." }
    }

    /// Pede o texto da nota com um pequeno diálogo e cria a nota na página atual.
    func pedirNota() {
        guard document != nil, pdfView?.currentPage != nil else {
            aviso = "Abra um documento primeiro."
            return
        }
        let alerta = NSAlert()
        alerta.messageText = "Nova nota"
        alerta.informativeText = "A nota fica no canto superior esquerdo da página atual."
        alerta.addButton(withTitle: "Adicionar")
        alerta.addButton(withTitle: "Cancelar")
        let campo = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        campo.placeholderString = "Texto da nota"
        alerta.accessoryView = campo
        alerta.window.initialFirstResponder = campo
        guard alerta.runModal() == .alertFirstButtonReturn else { return }
        adicionarNota(texto: campo.stringValue)
    }

    /// Leva a página e a posição de uma anotação.
    func ir(paraAnotacao a: Anotacao) {
        guard let pagina = document?.page(at: a.pagina) else { return }
        pdfView?.go(to: retanguloPagina(a.retangulo, pagina: pagina).insetBy(dx: -40, dy: -40), on: pagina)
    }

    /// Nota adesiva no canto superior esquerdo da página atual.
    func adicionarNota(texto: String) {
        let limpo = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpo.isEmpty, let doc = document, let pagina = pdfView?.currentPage else { return }
        let caixa = pagina.bounds(for: .mediaBox)
        let r = CGRect(x: caixa.minX + 40, y: caixa.maxY - 80 - 24, width: 24, height: 24)
        guard let normalizado = retanguloNormalizado(r, pagina: pagina) else { return }
        incluir(Anotacao(tipo: .nota, cor: .amarelo, pagina: doc.index(for: pagina), texto: limpo, retangulo: normalizado))
    }

    // MARK: Apagar e desfazer

    func removerAnotacao(_ id: UUID) {
        guard anotacoes.remover(id: id) != nil else { return }
        operacoes.registrar(.anotacao)
        retirarDoPDF(id)
    }

    /// ⌘Z: desfaz a operação mais recente, seja de anotação ou de páginas.
    func desfazer() {
        // No modo Desenhar, ⌘Z desfaz o último traço (ou apagamento da borracha).
        if desenho.ativo, podeDesfazerDesenho { desfazerDesenho(); return }
        guard let tipo = operacoes.topoDesfazer else { return }
        _ = operacoes.desfazer(atual: tipo)
        switch tipo {
        case .anotacao:
            if let efeito = anotacoes.desfazer() { espelhar(efeito) }
        case .paginas:
            guard let atual = document?.dataRepresentation(),
                  let anterior = historicoPaginas.desfazer(atual: atual) else { return }
            restaurarPaginas(anterior)
        }
    }

    /// ⇧⌘Z: refaz a operação desfeita mais recente.
    func refazer() {
        guard let tipo = operacoes.topoRefazer else { return }
        _ = operacoes.refazer(atual: tipo)
        switch tipo {
        case .anotacao:
            if let efeito = anotacoes.refazer() { espelhar(efeito) }
        case .paginas:
            guard let atual = document?.dataRepresentation(),
                  let proximo = historicoPaginas.refazer(atual: atual) else { return }
            restaurarPaginas(proximo)
        }
    }

    // MARK: Salvar

    /// Salva as anotações dentro do próprio PDF.
    @discardableResult
    func salvar() -> Bool {
        guard let doc = document, let arquivo = url else { return false }
        return gravar(doc, em: arquivo)
    }

    func salvarComo() {
        guard let doc = document else { return }
        let painel = NSSavePanel()
        painel.allowedContentTypes = [.pdf]
        painel.nameFieldStringValue = "\(titulo) (anotado).pdf"
        guard painel.runModal() == .OK, let destino = painel.url else { return }
        if gravar(doc, em: destino) {
            url = destino
            lembrarArquivo(destino)
        }
    }

    /// Pergunta antes de descartar alterações. Devolve falso se o usuário cancelou ou o salvamento falhou.
    func podeDescartarAlteracoes() -> Bool {
        guard temAlteracoes else { return true }
        let alerta = NSAlert()
        alerta.messageText = "Salvar as anotações antes de sair?"
        alerta.informativeText = "As anotações de \"\(titulo)\" ainda não foram salvas no PDF."
        alerta.addButton(withTitle: "Salvar")
        alerta.addButton(withTitle: "Descartar")
        alerta.addButton(withTitle: "Cancelar")
        switch alerta.runModal() {
        case .alertFirstButtonReturn: return salvar()
        case .alertSecondButtonReturn: return true
        default: return false
        }
    }

    // MARK: Carregar e espelhar

    /// Lê as anotações de destaque, sublinhado e nota que já existem no arquivo.
    func carregarAnotacoesExistentes(_ doc: PDFDocument) {
        var lista: [Anotacao] = []
        for i in 0..<doc.pageCount {
            guard let pagina = doc.page(at: i) else { continue }
            for anot in pagina.annotations {
                let tipo: TipoAnotacao
                switch anot.type ?? "" {
                case "Highlight": tipo = .destaque
                case "Underline": tipo = .sublinhado
                case "Text": tipo = .nota
                default: continue
                }
                guard let r = retanguloNormalizado(anot.bounds, pagina: pagina) else { continue }
                let a = Anotacao(tipo: tipo, cor: corMaisProxima(anot.color), pagina: i,
                                 texto: anot.contents ?? "", retangulo: r)
                lista.append(a)
                mapa[a.id] = anot
            }
        }
        anotacoes.carregar(lista)
    }

    private func incluir(_ a: Anotacao) {
        anotacoes.adicionar(a)
        operacoes.registrar(.anotacao)
        colocarNoPDF(a)
    }

    private func espelhar(_ efeito: Efeito) {
        switch efeito {
        case .adicionado(let a): colocarNoPDF(a)
        case .removido(let a): retirarDoPDF(a.id)
        }
    }

    private func colocarNoPDF(_ a: Anotacao) {
        guard let pagina = document?.page(at: a.pagina) else { return }
        let r = retanguloPagina(a.retangulo, pagina: pagina)
        let anot: PDFAnnotation
        switch a.tipo {
        case .destaque, .sublinhado:
            anot = PDFAnnotation(bounds: r, forType: a.tipo == .destaque ? .highlight : .underline, withProperties: nil)
            anot.quadrilateralPoints = [
                NSValue(point: CGPoint(x: 0, y: r.height)),
                NSValue(point: CGPoint(x: r.width, y: r.height)),
                NSValue(point: CGPoint(x: 0, y: 0)),
                NSValue(point: CGPoint(x: r.width, y: 0)),
            ]
            let base = Self.corNSColor(a.cor)
            anot.color = a.tipo == .destaque ? base.withAlphaComponent(0.5) : base
            anot.contents = a.texto
        case .nota:
            anot = PDFAnnotation(bounds: r, forType: .text, withProperties: nil)
            anot.contents = a.texto
            anot.color = Self.corNSColor(a.cor)
        }
        pagina.addAnnotation(anot)
        mapa[a.id] = anot
    }

    private func retirarDoPDF(_ id: UUID) {
        guard let anot = mapa.removeValue(forKey: id) else { return }
        anot.page?.removeAnnotation(anot)
    }

    private func gravar(_ doc: PDFDocument, em destino: URL) -> Bool {
        if doc.write(to: destino) {
            anotacoes.marcarSalvo()
            alteracaoPaginas = false
            alteracaoPdf = false
            return true
        }
        aviso = "Não consegui salvar em \"\(destino.lastPathComponent)\"."
        return false
    }

    // MARK: Conversões

    private func retanguloNormalizado(_ r: CGRect, pagina: PDFPage) -> Retangulo? {
        let caixa = pagina.bounds(for: .mediaBox)
        return Retangulo.normalizado(x: r.minX - caixa.minX, y: r.minY - caixa.minY,
                                     largura: r.width, altura: r.height,
                                     paginaLargura: caixa.width, paginaAltura: caixa.height)
    }

    func retanguloPagina(_ r: Retangulo, pagina: PDFPage) -> CGRect {
        let caixa = pagina.bounds(for: .mediaBox)
        return CGRect(x: caixa.minX + r.x * caixa.width, y: caixa.minY + r.y * caixa.height,
                      width: r.largura * caixa.width, height: r.altura * caixa.height)
    }

    static func corNSColor(_ cor: CorAnotacao) -> NSColor {
        switch cor {
        case .amarelo: return .systemYellow
        case .verde: return .systemGreen
        case .rosa: return .systemPink
        case .azul: return .systemBlue
        }
    }

    private func corMaisProxima(_ cor: NSColor?) -> CorAnotacao {
        guard let c = cor?.usingColorSpace(.sRGB) else { return .amarelo }
        if c.greenComponent > c.redComponent && c.greenComponent >= c.blueComponent { return .verde }
        if c.blueComponent > c.redComponent && c.blueComponent > c.greenComponent { return .azul }
        if c.redComponent > c.greenComponent && c.blueComponent > c.greenComponent { return .rosa }
        return .amarelo
    }
}

extension TipoAnotacao {
    /// Nome em pt-BR para listas.
    var rotulo: String {
        switch self {
        case .destaque: return "Destaque"
        case .sublinhado: return "Sublinhado"
        case .nota: return "Nota"
        }
    }
}

extension CorAnotacao {
    /// Nome em pt-BR para menus e listas.
    var nome: String {
        switch self {
        case .amarelo: return "Amarelo"
        case .verde: return "Verde"
        case .rosa: return "Rosa"
        case .azul: return "Azul"
        }
    }
}
