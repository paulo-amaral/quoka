import SwiftUI
import PDFKit
import AppKit
import CoreText
import QuokaCore

/// Opções do menu Marcar. Tudo é aplicado de uma vez, num passo só (⌘Z desfaz).
struct OpcoesMarcas: Equatable {
    // Números de página
    var numerar = false
    var posicaoNumero: PosicaoMarca = .baixoCentro
    var formatoNumero: FormatoNumero = .deTotal
    var numeroInicial = 1
    var tamanhoNumero: Double = 10

    // Cabeçalho e rodapé (aceitam {pagina}, {total}, {data}, {arquivo})
    var cabecalho = ""
    var rodape = ""
    var tamanhoTexto: Double = 9

    // Marca d'água
    var marcaDagua = false
    var usarImagem = false
    var textoMarca = "CONFIDENCIAL"
    var imagem: CGImage?
    var opacidade: Double = 0.25
    var graus: Double = 45
    var tamanhoMarca: Double = 240
    var mosaico = false

    // Carimbo (só na página atual)
    var carimbo = false
    var carimboPronto: CarimboPronto = .aprovado
    var carimboLivre = ""

    /// Páginas para números, cabeçalho, rodapé e marca. Vazio = todas.
    var paginas = ""

    static func == (a: OpcoesMarcas, b: OpcoesMarcas) -> Bool {
        a.numerar == b.numerar && a.posicaoNumero == b.posicaoNumero && a.formatoNumero == b.formatoNumero
            && a.numeroInicial == b.numeroInicial && a.tamanhoNumero == b.tamanhoNumero
            && a.cabecalho == b.cabecalho && a.rodape == b.rodape && a.tamanhoTexto == b.tamanhoTexto
            && a.marcaDagua == b.marcaDagua && a.usarImagem == b.usarImagem && a.textoMarca == b.textoMarca
            && a.imagem === b.imagem && a.opacidade == b.opacidade && a.graus == b.graus
            && a.tamanhoMarca == b.tamanhoMarca && a.mosaico == b.mosaico
            && a.carimbo == b.carimbo && a.carimboPronto == b.carimboPronto && a.carimboLivre == b.carimboLivre
            && a.paginas == b.paginas
    }

    /// Há algo para desenhar nas páginas (o carimbo é separado).
    var temMarcaNaPagina: Bool {
        (numerar || marcaDagua || !cabecalho.isEmpty || !rodape.isEmpty)
            && !(marcaDagua && usarImagem && imagem == nil)
            && !(marcaDagua && !usarImagem && textoMarca.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    var textoDoCarimbo: String {
        let livre = carimboLivre.trimmingCharacters(in: .whitespaces)
        return livre.isEmpty ? carimboPronto.texto(hoje: Date()) : livre
    }
}

/// Aplicar e pré-visualizar marcas. Quem monta a página é `PaginaMarcada`; aqui fica só o que desenhar.
extension DocumentModel {
    /// Aplica as marcas nas páginas escolhidas e, se pedido, carimba a página atual. Um ⌘Z desfaz tudo.
    @discardableResult
    func aplicarMarcas(_ opcoes: OpcoesMarcas) -> Bool {
        guard let doc = document else { return false }
        let total = doc.pageCount
        let indices: Set<Int>
        do {
            indices = Set(try Marcas.paginas(opcoes.paginas, total: total))
        } catch {
            aviso = "Não entendi as páginas. Use números como 1-3, 5."
            return false
        }
        let temPaginas = opcoes.temMarcaNaPagina && !indices.isEmpty
        guard temPaginas || opcoes.carimbo else {
            aviso = "Escolha pelo menos uma marca para aplicar."
            return false
        }
        // Checa tudo antes de mexer: montar uma página move as anotações dela.
        let alvo = temPaginas ? indices : []
        for i in alvo where doc.page(at: i)?.pageRef == nil {
            aviso = "Não consegui ler a página \(i + 1)."
            return false
        }
        let nome = titulo
        let carimboEm = opcoes.carimbo ? indicePagina : nil

        return editarPaginas { doc in
            for i in 0..<doc.pageCount {
                let marcar = alvo.contains(i)
                let carimbar = carimboEm == i
                guard marcar || carimbar, let original = doc.page(at: i) else { continue }
                guard let nova = PaginaMarcada.montar(substituindo: original, desenhar: { ctx, caixa, rotacao in
                    if marcar { DocumentModel.desenharMarcas(opcoes, ctx: ctx, caixa: caixa, rotacao: rotacao, indice: i, total: total, arquivo: nome) }
                }) else { continue }
                if carimbar { DocumentModel.adicionarCarimbo(opcoes, a: nova) }
                doc.removePage(at: i)
                doc.insert(nova, at: i)
            }
            return true
        }
    }

    /// Prévia real: monta a página atual (cópia) com as mesmas regras de `aplicarMarcas`, sem mexer no documento.
    func previaMarcas(_ opcoes: OpcoesMarcas) -> NSImage? {
        guard let doc = document, let original = doc.page(at: indicePagina),
              let copia = original.copy() as? PDFPage else { return nil }
        let total = doc.pageCount
        let marcar = (try? Marcas.paginas(opcoes.paginas, total: total))?.contains(indicePagina) ?? false
        guard let nova = PaginaMarcada.montar(substituindo: copia, desenhar: { ctx, caixa, rotacao in
            if marcar && opcoes.temMarcaNaPagina {
                DocumentModel.desenharMarcas(opcoes, ctx: ctx, caixa: caixa, rotacao: rotacao, indice: indicePagina, total: total, arquivo: titulo)
            }
        }) else { return nil }
        if opcoes.carimbo { DocumentModel.adicionarCarimbo(opcoes, a: nova) }
        let caixa = nova.bounds(for: .mediaBox)
        let largura: CGFloat = 360
        let tamanho = NSSize(width: largura, height: largura * caixa.height / max(caixa.width, 1))
        return nova.thumbnail(of: tamanho, for: .mediaBox)
    }

    /// Metadados: título, autor, assunto e palavras-chave. Vazio apaga o campo. Passa por `editarPaginas` (⌘Z).
    @discardableResult
    func aplicarPropriedades(titulo: String, autor: String, assunto: String, palavrasChave: String) -> Bool {
        editarPaginas { doc in
            doc.documentAttributes = [
                PDFDocumentAttribute.titleAttribute: Metadados.valor(titulo) ?? "",
                PDFDocumentAttribute.authorAttribute: Metadados.valor(autor) ?? "",
                PDFDocumentAttribute.subjectAttribute: Metadados.valor(assunto) ?? "",
                PDFDocumentAttribute.keywordsAttribute: Metadados.palavrasChave(palavrasChave),
            ]
            return true
        }
    }

    // MARK: Desenho

    /// Desenha números, cabeçalho, rodapé e marca d'água numa página (contexto em coordenadas da mídia).
    static func desenharMarcas(_ o: OpcoesMarcas, ctx: CGContext, caixa: CGRect, rotacao: Int, indice: Int, total: Int, arquivo: String) {
        let tela = PaginaMarcada.tamanhoNaTela(caixa: caixa, rotacao: rotacao)
        let data = Marcas.dataCurta(Date())
                let pagina = indice + 1

        if o.numerar {
            let texto = o.formatoNumero.texto(numero: Marcas.numero(indice: indice, inicial: o.numeroInicial), total: total)
            desenharLinha(texto, tamanho: o.tamanhoNumero, posicao: o.posicaoNumero, tela: tela, caixa: caixa, rotacao: rotacao, ctx: ctx)
        }
        if !o.cabecalho.isEmpty {
            let texto = Marcas.preencher(o.cabecalho, pagina: pagina, total: total, data: data, arquivo: arquivo)
            desenharLinha(texto, tamanho: o.tamanhoTexto, posicao: .cimaCentro, tela: tela, caixa: caixa, rotacao: rotacao, ctx: ctx)
        }
        if !o.rodape.isEmpty {
            let texto = Marcas.preencher(o.rodape, pagina: pagina, total: total, data: data, arquivo: arquivo)
            desenharLinha(texto, tamanho: o.tamanhoTexto, posicao: .baixoCentro, tela: tela, caixa: caixa, rotacao: rotacao, ctx: ctx)
        }
        if o.marcaDagua {
            desenharMarcaDagua(o, tela: tela, caixa: caixa, rotacao: rotacao, ctx: ctx)
        }
    }

    /// Texto numa das seis posições (origem na tela), com a mesma orientação do OCR.
    private static func desenharLinha(_ texto: String, tamanho: Double, posicao: PosicaoMarca, tela: CGSize, caixa: CGRect, rotacao: Int, ctx: CGContext) {
        let fonte = PaginaMarcada.fonte(CGFloat(tamanho))
        let larg = PaginaMarcada.largura(de: texto, fonte: fonte)
        let alt = CGFloat(tamanho) * 1.3
        let o = posicao.origem(paginaLargura: Double(tela.width), paginaAltura: Double(tela.height), larguraMarca: Double(larg), alturaMarca: Double(alt))
        let origem = CGPoint(x: CGFloat(o.x), y: CGFloat(o.y))
        let caixaTela = CGRect(x: origem.x, y: origem.y, width: larg, height: alt)
        PaginaMarcada.desenharTexto(texto, tela: caixaTela, fonte: fonte, cor: CGColor(gray: 0.15, alpha: 1), midia: caixa, rotacao: rotacao, ctx: ctx)
    }

    /// Marca d'água centrada, ou em mosaico. Texto ou imagem, com opacidade e ângulo.
    private static func desenharMarcaDagua(_ o: OpcoesMarcas, tela: CGSize, caixa: CGRect, rotacao: Int, ctx: CGContext) {
        let cor = CGColor(gray: 0.5, alpha: 1)
        var largura: CGFloat, altura: CGFloat
        let desenhar: (CGContext) -> Void
        if o.usarImagem, let imagem = o.imagem {
            largura = CGFloat(o.tamanhoMarca)
            altura = largura * CGFloat(imagem.height) / CGFloat(max(imagem.width, 1))
            desenhar = { c in c.draw(imagem, in: CGRect(x: -largura / 2, y: -altura / 2, width: largura, height: altura)) }
        } else {
            let fonte = PaginaMarcada.fonte(CGFloat(o.tamanhoMarca) / 4)
            let texto = o.textoMarca
            largura = PaginaMarcada.largura(de: texto, fonte: fonte)
            altura = CGFloat(o.tamanhoMarca) / 4 * 1.3
            let linha = CTLineCreateWithAttributedString(NSAttributedString(string: texto, attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): fonte,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): cor,
            ]))
            desenhar = { c in
                c.textPosition = CGPoint(x: -largura / 2, y: -altura / 2 + altura * 0.22)
                CTLineDraw(linha, c)
            }
        }

        var centros: [CGPoint] = []
        if o.mosaico {
            centros = Marcas.mosaico(paginaLargura: Double(tela.width), paginaAltura: Double(tela.height),
                                     larguraMarca: Double(largura), alturaMarca: Double(altura)).map {
                CGPoint(x: $0.x + Double(largura) / 2, y: $0.y + Double(altura) / 2)
            }
        } else {
            let c = Marcas.centro(paginaLargura: Double(tela.width), paginaAltura: Double(tela.height),
                                  larguraMarca: Double(largura), alturaMarca: Double(altura))
            centros = [CGPoint(x: c.x + Double(largura) / 2, y: c.y + Double(altura) / 2)]
        }
        for centro in centros {
            // Converte o centro da tela para a mídia (origem embaixo à esquerda).
            let p = CamadaTexto.mapearParaMidia(x: centro.x, y: centro.y, mediaW: caixa.width, mediaH: caixa.height, rotacao: rotacao)
            let midia = CGPoint(x: caixa.minX + p.x, y: caixa.minY + caixa.height - p.y)
            PaginaMarcada.desenharMarca(desenhar, centro: midia, opacidade: CGFloat(o.opacidade), graus: o.graus, rotacao: rotacao, ctx: ctx)
        }
    }

    /// Carimbo: anotação de tipo Stamp no canto superior direito da página, como a assinatura.
    private static func adicionarCarimbo(_ o: OpcoesMarcas, a pagina: PDFPage) {
        let caixa = pagina.bounds(for: .mediaBox)
        let tela = PaginaMarcada.tamanhoNaTela(caixa: caixa, rotacao: pagina.rotation)
        let larg: CGFloat = 180, alt: CGFloat = 52
        let telaCaixa = CGRect(x: tela.width - CGFloat(Marcas.margem) - larg, y: CGFloat(Marcas.margem), width: larg, height: alt)
        let anotacao = CarimboAnotacao(bounds: PaginaMarcada.caixaNaMidia(telaCaixa, midia: caixa, rotacao: pagina.rotation),
                                       texto: o.textoDoCarimbo)
        pagina.addAnnotation(anotacao)
    }
}
