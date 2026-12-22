import AppKit
import PDFKit
import QuokaCore

/// Detectar campos: lê cada página com o Vision, acha campos com `Formularios.detectarCampos`
/// e cria widgets de formulário de verdade no PDF, que o PDFKit já deixa preencher.
/// Tudo entra num passo só de `editarPaginas`, então ⌘Z desfaz a detecção inteira.
extension DocumentModel {
    func detectarCamposFormulario() {
        guard let alvo = document, ocrTarefa == nil else { return }
        ocrProgresso = 0
        tituloProgresso = "Procurando campos…"
        ocrTarefa = Task { [self] in
            var achados: [Int: [CampoDetectado]] = [:]
            var falhas = 0
            for indice in 0..<alvo.pageCount {
                guard !Task.isCancelled, let pagina = alvo.page(at: indice) else { break }
                do {
                    let leitura = try await ReconhecimentoTexto.linhasERetangulos(de: pagina)
                    let midia = pagina.bounds(for: .mediaBox)
                    let existentes = pagina.annotations.filter { $0.type == "Widget" }
                        .map { CamadaTexto.caixaNaTela($0.bounds, midia: midia, rotacao: pagina.rotation) }
                    let tela = CamadaTexto.tamanhoNaTela(de: pagina)
                    achados[indice] = Formularios.detectarCampos(
                        linhas: leitura.linhas, retangulos: leitura.retangulos, existentes: existentes,
                        larguraPagina: tela.width, alturaPagina: tela.height)
                } catch {
                    falhas += 1
                }
                ocrProgresso = OCR.progresso(concluidas: indice + 1, total: alvo.pageCount)
            }

            guard document === alvo else { return }
            let cancelado = Task.isCancelled
            ocrProgresso = nil
            ocrTarefa = nil

            let total = achados.values.map(\.count).reduce(0, +)
            if total > 0 {
                _ = editarPaginas { doc in
                    var nomes = Set(Self.nomesDeCampos(doc))
                    for (indice, campos) in achados {
                        guard let pagina = doc.page(at: indice) else { continue }
                        for campo in campos {
                            pagina.addAnnotation(Self.widget(campo, pagina: pagina, numero: indice + 1, nomes: &nomes))
                        }
                    }
                    return true
                }
            }

            let paginas = achados.values.filter { !$0.isEmpty }.count
            var texto = total == 0
                ? "Não encontrei campos para preencher. Funciona melhor com linhas \"____\", rótulos com \":\" e caixas desenhadas."
                : "Encontrei \(total) campo(s) em \(paginas) página(s). Clique num campo para preencher; ⌘Z desfaz."
            if cancelado { texto = "A busca foi cancelada. " + texto }
            if falhas > 0 { texto += " Não consegui ler \(falhas) página(s)." }
            aviso = texto
            avisoTitulo = "Detectar campos"
        }
    }

    private static func nomesDeCampos(_ doc: PDFDocument) -> [String] {
        (0..<doc.pageCount).flatMap { doc.page(at: $0)?.annotations.compactMap(\.fieldName) ?? [] }
    }

    /// Widget de texto ou caixa de seleção. O nome é único no documento: campos com o mesmo nome
    /// dividiriam o valor, então um nome repetido ganha a página ("Nome (p. 2)").
    private static func widget(_ campo: CampoDetectado, pagina: PDFPage, numero: Int, nomes: inout Set<String>) -> PDFAnnotation {
        let caixa = CamadaTexto.caixaNaMidia(x: campo.x, y: campo.y, largura: campo.largura, altura: campo.altura,
                                             midia: pagina.bounds(for: .mediaBox), rotacao: pagina.rotation)
        let anotacao = PDFAnnotation(bounds: caixa, forType: .widget, withProperties: nil)
        var nome = campo.nome
        if nomes.contains(nome) { nome += " (p. \(numero))" }
        var n = 2
        while nomes.contains(nome) { nome = "\(campo.nome) (p. \(numero)) \(n)"; n += 1 }
        nomes.insert(nome)
        anotacao.fieldName = nome
        // /TU é o nome que os leitores de PDF mostram ao passar o mouse sobre o campo.
        anotacao.setValue(campo.nome as NSString, forAnnotationKey: PDFAnnotationKey(rawValue: "/TU"))
        anotacao.backgroundColor = NSColor.systemBlue.withAlphaComponent(0.1)
        switch campo.tipo {
        case .texto:
            anotacao.widgetFieldType = .text
            anotacao.widgetStringValue = ""
            anotacao.font = NSFont.systemFont(ofSize: min(12, max(7, caixa.height * 0.65)))
        case .caixaSelecao:
            anotacao.widgetFieldType = .button
            anotacao.widgetControlType = .checkBoxControl
            anotacao.buttonWidgetStateString = "Sim"
            anotacao.buttonWidgetState = .offState
        }
        return anotacao
    }
}
