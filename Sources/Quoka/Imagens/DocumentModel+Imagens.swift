import SwiftUI
import PDFKit
import AppKit
import CoreImage
import QuokaCore

/// Operações locais de imagem e otimização da v0.8:
/// PDF→imagens, imagens→PDF, extração de imagens, compressão e ajuste de cores (com ⌘Z).
extension DocumentModel {
    // MARK: 1. PDF → Imagens

    func exportarPaginasComoImagens(paginasTexto: String, formato: FormatoImagem, dpi: ResolucaoDPI, pasta: URL) throws -> Int {
        guard let doc = document else { return 0 }
        let indices = try Imagens.paginas(paginasTexto, total: doc.pageCount)
        let escala = CGFloat(dpi.escala)
        var exportadas = 0
        for indice in indices {
            guard let pagina = doc.page(at: indice),
                  let imagem = Self.renderizarPaginaNaTela(pagina, escala: escala),
                  let dados = Self.codificarImagem(imagem, formato: formato, qualidadeJPEG: 0.9) else { continue }
            let nome = Imagens.nomeArquivoExportado(
                base: titulo,
                pagina: indice + 1,
                totalPaginas: doc.pageCount,
                formato: formato
            )
            try dados.write(to: pasta.appendingPathComponent(nome))
            exportadas += 1
        }
        return exportadas
    }

    // MARK: 2. Imagens → PDF

    static func criarPDFDeImagens(urls: [URL], destino: TamanhoPaginaDestino) -> Data? {
        guard !urls.isEmpty else { return nil }
        let dados = NSMutableData()
        guard let consumidor = CGDataConsumer(data: dados as CFMutableData),
              let ctx = CGContext(consumer: consumidor, mediaBox: nil, nil) else { return nil }

        var paginasCriadas = 0
        for arquivo in urls {
            guard let img = NSImage(contentsOf: arquivo) else { continue }
            let tamanho = img.size
            guard tamanho.width > 0, tamanho.height > 0 else { continue }
            let quadro = Imagens.quadroAjustado(
                imagemLargura: tamanho.width,
                imagemAltura: tamanho.height,
                destino: destino
            )
            var mediaBox = CGRect(x: 0, y: 0, width: quadro.paginaLargura, height: quadro.paginaAltura)
            ctx.beginPage(mediaBox: &mediaBox)
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            ctx.fill(mediaBox)

            let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = nsCtx
            img.draw(
                in: CGRect(x: quadro.x, y: quadro.y, width: quadro.largura, height: quadro.altura),
                from: .zero,
                operation: .sourceOver,
                fraction: 1.0
            )
            NSGraphicsContext.restoreGraphicsState()
            ctx.endPage()
            paginasCriadas += 1
        }
        ctx.closePDF()
        return paginasCriadas > 0 ? (dados as Data) : nil
    }

    // MARK: 3. Extrair imagens

    /// Extrai as imagens embutidas renderizando a área de cada XObject Image na página (mantém rotação e cores).
    func extrairImagensEmbutidas(para pasta: URL) throws -> Int {
        guard let doc = document else { return 0 }
        var totalExtraidas = 0
        let escala: CGFloat = 2.0

        for indice in 0..<doc.pageCount {
            guard let pagina = doc.page(at: indice),
                  let pageRef = pagina.pageRef else { continue }
            let caixas = Self.caixasDeImagens(em: pageRef)
            guard !caixas.isEmpty,
                  let imagemPagina = Self.renderizarPaginaNaTela(pagina, escala: escala) else { continue }

            let transformacao = pagina.transform(for: .mediaBox)
            let alturaPx = CGFloat(imagemPagina.height)
            let larguraPx = CGFloat(imagemPagina.width)

            for caixaMidia in caixas {
                let caixaTela = caixaMidia.applying(transformacao)
                let rectPx = CGRect(
                    x: caixaTela.minX * escala,
                    y: alturaPx - caixaTela.maxY * escala,
                    width: caixaTela.width * escala,
                    height: caixaTela.height * escala
                ).integral.intersection(CGRect(x: 0, y: 0, width: larguraPx, height: alturaPx))
                guard rectPx.width >= 4, rectPx.height >= 4,
                      let recorte = imagemPagina.cropping(to: rectPx),
                      let png = Self.codificarImagem(recorte, formato: .png, qualidadeJPEG: 1.0) else { continue }
                totalExtraidas += 1
                let nome = "\(titulo)-img-\(String(format: "%02d", totalExtraidas)).png"
                try png.write(to: pasta.appendingPathComponent(nome))
            }
        }
        return totalExtraidas
    }

    func extrairImagensComPainel() {
        guard document != nil else { return }
        let painel = NSOpenPanel()
        painel.title = "Escolher pasta para as imagens extraídas"
        painel.prompt = "Extrair"
        painel.canChooseDirectories = true
        painel.canChooseFiles = false
        painel.canCreateDirectories = true
        guard painel.runModal() == .OK, let pasta = painel.url else { return }
        do {
            let quantidade = try extrairImagensEmbutidas(para: pasta)
            avisoTitulo = "Extrair imagens"
            aviso = quantidade == 0
                ? "Nenhuma imagem embutida encontrada neste PDF."
                : "\(quantidade) \(quantidade == 1 ? "imagem extraída" : "imagens extraídas") para \"\(pasta.lastPathComponent)\"."
        } catch {
            avisoTitulo = "Extrair imagens"
            aviso = "Não consegui extrair as imagens: \(error.localizedDescription)"
        }
    }

    // MARK: 4. Comprimir PDF

    func gerarPDFComprimido(nivel: NivelCompressao) -> (dados: Data, tamanhoAntes: Int64, tamanhoDepois: Int64)? {
        guard let doc = document, let originais = doc.dataRepresentation() else { return nil }
        let antes = Int64(originais.count)
        let escala = CGFloat(nivel.dpiMaximo) / 72.0

        let dados = NSMutableData()
        guard let consumidor = CGDataConsumer(data: dados as CFMutableData),
              let ctx = CGContext(consumer: consumidor, mediaBox: nil, nil) else { return nil }

        for indice in 0..<doc.pageCount {
            guard let pagina = doc.page(at: indice) else { continue }
            let tela = PaginaMarcada.tamanhoNaTela(caixa: pagina.bounds(for: .mediaBox), rotacao: pagina.rotation)
            var mediaBox = CGRect(origin: .zero, size: tela)
            guard let render = Self.renderizarPaginaNaTela(pagina, escala: escala),
                  let jpeg = Self.codificarImagem(render, formato: .jpeg, qualidadeJPEG: nivel.qualidadeJPEG),
                  let provedor = CGDataProvider(data: jpeg as CFData),
                  let imgComprimida = CGImage(jpegDataProviderSource: provedor, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else {
                continue
            }
            ctx.beginPage(mediaBox: &mediaBox)
            ctx.draw(imgComprimida, in: mediaBox)
            ctx.endPage()
        }
        ctx.closePDF()
        return (dados as Data, antes, Int64(dados.length))
    }

    /// A cópia comprimida sai sem senha: num PDF protegido, só "Salvar como…", para o original continuar protegido.
    func aplicarPDFComprimido(_ dados: Data, substituirAtual: Bool) {
        if substituirAtual, let destino = url {
            guard document?.isEncrypted != true else {
                aviso = "Este PDF tem senha e a versão comprimida sairia sem ela. Use Salvar como… para gerar uma cópia."
                return
            }
            do {
                try dados.write(to: destino)
                // Mesma aba: relê o arquivo (abrir só traria a aba de volta, com o PDF antigo).
                carregar(destino, perguntar: false)
            } catch {
                aviso = "Não consegui salvar o arquivo comprimido: \(error.localizedDescription)"
            }
            return
        }
        let painel = NSSavePanel()
        painel.allowedContentTypes = [.pdf]
        painel.nameFieldStringValue = "\(titulo) (comprimido).pdf"
        guard painel.runModal() == .OK, let destino = painel.url else { return }
        do {
            try dados.write(to: destino)
            abrir(destino)
        } catch {
            aviso = "Não consegui salvar o arquivo comprimido: \(error.localizedDescription)"
        }
    }

    // MARK: 5. Ajustar cores (com ⌘Z)

    @discardableResult
    func aplicarAjusteCor(_ ajuste: AjusteCorPagina, paginasTexto: String) throws -> Bool {
        guard let doc = document else { return false }
        let indices = Set(try Imagens.paginas(paginasTexto, total: doc.pageCount))
        guard !indices.isEmpty else { return false }
        let ciContext = CIContext()

        return editarPaginas { doc in
            var alterou = false
            for indice in indices.sorted() {
                guard let original = doc.page(at: indice),
                      let nova = Self.paginaComAjusteCor(original, ajuste: ajuste, ciContext: ciContext) else { continue }
                doc.removePage(at: indice)
                doc.insert(nova, at: indice)
                alterou = true
            }
            return alterou
        }
    }

    // MARK: Auxiliares de renderização

    /// Renderiza a página como aparece na tela (já girada) com fundo branco.
    static func renderizarPaginaNaTela(_ pagina: PDFPage, escala: CGFloat) -> CGImage? {
        let caixa = pagina.bounds(for: .mediaBox)
        let tela = PaginaMarcada.tamanhoNaTela(caixa: caixa, rotacao: pagina.rotation)
        let largura = max(1, Int((tela.width * escala).rounded()))
        let altura = max(1, Int((tela.height * escala).rounded()))
        guard let ctx = CGContext(
            data: nil,
            width: largura,
            height: altura,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: largura, height: altura))
        ctx.scaleBy(x: escala, y: escala)
        ctx.concatenate(pagina.transform(for: .mediaBox))
        pagina.draw(with: .mediaBox, to: ctx)
        return ctx.makeImage()
    }

    private static func paginaComAjusteCor(_ original: PDFPage, ajuste: AjusteCorPagina, ciContext: CIContext) -> PDFPage? {
        var caixa = original.bounds(for: .mediaBox)
        guard caixa.width > 0, caixa.height > 0, let referencia = original.pageRef else { return nil }
        let escala: CGFloat = 2.0
        let w = max(1, Int((caixa.width * escala).rounded()))
        let h = max(1, Int((caixa.height * escala).rounded()))

        guard let bmp = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        bmp.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        bmp.fill(CGRect(x: 0, y: 0, width: w, height: h))
        bmp.scaleBy(x: escala, y: escala)
        bmp.translateBy(x: -caixa.minX, y: -caixa.minY)
        bmp.drawPDFPage(referencia)
        guard let bruta = bmp.makeImage() else { return nil }

        let entrada = CIImage(cgImage: bruta)
        let filtrada: CIImage?
        switch ajuste {
        case .tonsDeCinza:
            let f = CIFilter(name: "CIColorControls")
            f?.setValue(entrada, forKey: kCIInputImageKey)
            f?.setValue(0.0, forKey: kCIInputSaturationKey)
            filtrada = f?.outputImage
        case .inverterCores:
            let f = CIFilter(name: "CIColorInvert")
            f?.setValue(entrada, forKey: kCIInputImageKey)
            filtrada = f?.outputImage
        }
        guard let saida = filtrada,
              let finalCG = ciContext.createCGImage(saida, from: entrada.extent) else { return nil }

        let dados = NSMutableData()
        guard let consumidor = CGDataConsumer(data: dados as CFMutableData),
              let pdfCtx = CGContext(consumer: consumidor, mediaBox: &caixa, nil) else { return nil }
        pdfCtx.beginPDFPage(nil)
        pdfCtx.draw(finalCG, in: caixa)
        pdfCtx.endPDFPage()
        pdfCtx.closePDF()

        guard let novoDoc = PDFDocument(data: dados as Data), let nova = novoDoc.page(at: 0) else { return nil }
        nova.rotation = original.rotation
        for anotacao in original.annotations {
            original.removeAnnotation(anotacao)
            nova.addAnnotation(anotacao)
        }
        return nova
    }

    static func codificarImagem(_ cgImage: CGImage, formato: FormatoImagem, qualidadeJPEG: Double) -> Data? {
        let rep = NSBitmapImageRep(cgImage: cgImage)
        switch formato {
        case .png:
            return rep.representation(using: .png, properties: [:])
        case .jpeg:
            return rep.representation(using: .jpeg, properties: [.compressionFactor: qualidadeJPEG])
        }
    }

    // MARK: Scanner de caixas de imagem em CGPDFPage

    private final class EstadoScannerImagens {
        var pilha: [CGAffineTransform] = [.identity]
        var xObjects: CGPDFDictionaryRef?
        var caixas: [CGRect] = []
    }

    private static func caixasDeImagens(em pageRef: CGPDFPage) -> [CGRect] {
        let estado = EstadoScannerImagens()
        if let dict = pageRef.dictionary {
            var recursos: CGPDFDictionaryRef?
            if CGPDFDictionaryGetDictionary(dict, "Resources", &recursos), let recursos {
                var xobj: CGPDFDictionaryRef?
                if CGPDFDictionaryGetDictionary(recursos, "XObject", &xobj) {
                    estado.xObjects = xobj
                }
            }
        }
        guard estado.xObjects != nil, let tabela = CGPDFOperatorTableCreate() else { return [] }
        CGPDFOperatorTableSetCallback(tabela, "q") { _, info in
            guard let info else { return }
            let e = Unmanaged<EstadoScannerImagens>.fromOpaque(info).takeUnretainedValue()
            e.pilha.append(e.pilha.last ?? .identity)
        }
        CGPDFOperatorTableSetCallback(tabela, "Q") { _, info in
            guard let info else { return }
            let e = Unmanaged<EstadoScannerImagens>.fromOpaque(info).takeUnretainedValue()
            if e.pilha.count > 1 { e.pilha.removeLast() }
        }
        CGPDFOperatorTableSetCallback(tabela, "cm") { scanner, info in
            guard let info else { return }
            let e = Unmanaged<EstadoScannerImagens>.fromOpaque(info).takeUnretainedValue()
            var a: CGPDFReal = 0, b: CGPDFReal = 0, c: CGPDFReal = 0
            var d: CGPDFReal = 0, tx: CGPDFReal = 0, ty: CGPDFReal = 0
            guard CGPDFScannerPopNumber(scanner, &ty),
                  CGPDFScannerPopNumber(scanner, &tx),
                  CGPDFScannerPopNumber(scanner, &d),
                  CGPDFScannerPopNumber(scanner, &c),
                  CGPDFScannerPopNumber(scanner, &b),
                  CGPDFScannerPopNumber(scanner, &a) else { return }
            let m = CGAffineTransform(a: a, b: b, c: c, d: d, tx: tx, ty: ty)
            let topo = e.pilha.last ?? .identity
            e.pilha[e.pilha.count - 1] = m.concatenating(topo)
        }
        CGPDFOperatorTableSetCallback(tabela, "Do") { scanner, info in
            guard let info else { return }
            let e = Unmanaged<EstadoScannerImagens>.fromOpaque(info).takeUnretainedValue()
            var nomePtr: UnsafePointer<CChar>?
            guard CGPDFScannerPopName(scanner, &nomePtr), let nomePtr, let xObjects = e.xObjects else { return }
            var stream: CGPDFStreamRef?
            guard CGPDFDictionaryGetStream(xObjects, nomePtr, &stream), let stream,
                  let streamDict = CGPDFStreamGetDictionary(stream) else { return }
            var subtipo: UnsafePointer<CChar>?
            guard CGPDFDictionaryGetName(streamDict, "Subtype", &subtipo), let subtipo,
                  String(cString: subtipo) == "Image" else { return }
            let ctm = e.pilha.last ?? .identity
            let caixa = CGRect(x: 0, y: 0, width: 1, height: 1).applying(ctm)
            e.caixas.append(caixa)
        }

        let stream = CGPDFContentStreamCreateWithPage(pageRef)
        let scanner = CGPDFScannerCreate(stream, tabela, Unmanaged.passUnretained(estado).toOpaque())
        CGPDFScannerScan(scanner)
        CGPDFScannerRelease(scanner)
        CGPDFContentStreamRelease(stream)
        CGPDFOperatorTableRelease(tabela)
        return estado.caixas
    }
}
