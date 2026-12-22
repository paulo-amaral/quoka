import SwiftUI
import PDFKit
import AppKit
import QuokaCore

/// Assinatura em posicionamento: imagem, página e caixa em coordenadas normalizadas.
struct ColocacaoAssinatura {
    let imagem: NSImage
    let assinatura: Assinatura
    let pagina: Int
    var retangulo: Retangulo
    /// Proporção largura/altura da caixa dentro da página, para manter a imagem sem distorção.
    let proporcao: Double
}

/// Proteção, senha, achatamento, formulários e assinatura. Cada gravação escolhe um arquivo novo.
extension DocumentModel {

    // MARK: Proteger e senha

    /// Fecha a folha e pede o arquivo novo. Senhas só chegam como argumento e não são guardadas.
    func protegerPDF(senhaAbrir: String, senhaDono: String, permissoes: Permissoes) {
        guard document != nil else { return }
        protegendo = false
        DispatchQueue.main.async { [weak self] in
            guard let self, let doc = self.document,
                  let destino = self.escolherNovoArquivo(sugestao: "\(self.titulo) (protegido).pdf") else { return }
            let ok = ProtecaoPDF.gravarProtegido(doc, em: destino,
                                                 senhaAbrir: senhaAbrir,
                                                 senhaDono: senhaDono,
                                                 permissoes: permissoes)
            if !ok { self.aviso = "Não consegui proteger o PDF." }
        }
    }

    /// Grava uma cópia sem senha. Só faz sentido para um PDF que você conseguiu abrir.
    func removerSenha() {
        guard let doc = document else { return }
        guard doc.isEncrypted else {
            aviso = "Este PDF não tem senha para abrir."
            return
        }
        DispatchQueue.main.async { [weak self] in
            guard let self,
                  let destino = self.escolherNovoArquivo(sugestao: "\(self.titulo) (sem senha).pdf") else { return }
            if !ProtecaoPDF.gravarSemSenha(doc, em: destino) {
                self.aviso = "Não consegui salvar o PDF sem senha."
            }
        }
    }

    // MARK: Achatar

    /// Anotações e campos preenchidos viram conteúdo fixo, em arquivo novo. O original fica como está.
    func achatarSalvandoComo() {
        guard let doc = document else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self,
                  let destino = self.escolherNovoArquivo(sugestao: "\(self.titulo) (achatado).pdf") else { return }
            if !ProtecaoPDF.achatar(doc, em: destino) {
                self.aviso = "Não consegui achatar o PDF."
            }
        }
    }

    // MARK: Formulário

    /// Esvazia campos de texto, lista e caixas de seleção. Marca o documento como alterado.
    func limparFormulario() {
        guard let doc = document else { return }
        var campos = 0
        for indice in 0..<doc.pageCount {
            guard let pagina = doc.page(at: indice) else { continue }
            for anotacao in pagina.annotations {
                if let texto = anotacao as? PDFAnnotationTextWidget {
                    texto.setStringValue("")
                    campos += 1
                } else if let lista = anotacao as? PDFAnnotationChoiceWidget {
                    lista.setStringValue("")
                    campos += 1
                } else if let botao = anotacao as? PDFAnnotationButtonWidget {
                    botao.setState(0)
                    campos += 1
                }
            }
        }
        if campos == 0 {
            aviso = "Este PDF não tem campos de formulário."
        } else {
            alteracaoPdf = true
        }
    }

    // MARK: Assinatura

    func iniciarColocacao(imagem: NSImage, assinatura: Assinatura) {
        guard document != nil, let pagina = pdfView?.currentPage,
              let indice = document?.index(for: pagina) else {
            aviso = "Abra uma página antes de colocar a assinatura."
            return
        }
        let caixa = pagina.bounds(for: .mediaBox)
        let aspectoImagem = imagem.size.width / max(imagem.size.height, 1)
        let proporcao = aspectoImagem * caixa.height / max(caixa.width, 1)
        colocando = ColocacaoAssinatura(
            imagem: imagem,
            assinatura: assinatura,
            pagina: indice,
            retangulo: Posicionamento.inicial(largura: 0.3, proporcaoImagem: proporcao),
            proporcao: proporcao)
    }

    func atualizarColocacao(_ retangulo: Retangulo) {
        colocando?.retangulo = retangulo
    }

    func cancelarColocacao() {
        colocando = nil
    }

    /// Adiciona a assinatura como anotação de imagem na página escolhida.
    func aplicarAssinatura() {
        guard let colocacao = colocando, let pagina = document?.page(at: colocacao.pagina) else {
            colocando = nil
            return
        }
        let caixa = retanguloPagina(colocacao.retangulo, pagina: pagina)
        let assinatura = ImagemAssinatura(bounds: caixa, imagem: colocacao.imagem)
        pagina.addAnnotation(assinatura)
        colocando = nil
        registrarObjeto(.adicionado(pagina: pagina, anotacao: assinatura))
    }

    /// Caixa da página em coordenadas da visualização PDF, para desenhar a moldura por cima.
    func telaDaPagina(_ indice: Int) -> CGRect? {
        guard let view = pdfView, let pagina = document?.page(at: indice) else { return nil }
        let r = view.convert(pagina.bounds(for: .mediaBox), from: pagina)
        let y = view.isFlipped ? r.minY : view.bounds.height - r.maxY
        return CGRect(x: r.minX, y: y, width: r.width, height: r.height)
    }

    // MARK: Arquivo novo

    /// Pede um arquivo novo. Recusa o próprio arquivo aberto, para não substituir o original sem querer.
    private func escolherNovoArquivo(sugestao: String) -> URL? {
        let painel = NSSavePanel()
        painel.allowedContentTypes = [.pdf]
        painel.nameFieldStringValue = sugestao
        guard painel.runModal() == .OK, let destino = painel.url else { return nil }
        if destino.standardizedFileURL == url?.standardizedFileURL {
            aviso = "Escolha outro nome. O arquivo aberto não é substituído por estas ações."
            return nil
        }
        return destino
    }
}
