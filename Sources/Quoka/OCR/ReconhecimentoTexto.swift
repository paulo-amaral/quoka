import AppKit
import PDFKit
import Vision
import QuokaCore

/// Adaptador do Vision: desenha a página e lê o texto dela. Fica fora da lógica pura do Core.
enum ReconhecimentoTexto {
    /// Lê uma página como aparece na tela (já girada). Desenha em escala 2x, para o reconhecimento ser mais preciso.
    /// As caixas devolvidas são normalizadas sobre essa imagem; `CamadaTexto` converte de volta para a mídia.
    static func linhas(de pagina: PDFPage) async throws -> [LinhaOCR] {
        let tela = CamadaTexto.tamanhoNaTela(de: pagina)
        let alvo = NSSize(width: tela.width * 2, height: tela.height * 2)
        guard let imagem = pagina.thumbnail(of: alvo, for: .mediaBox).cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return []
        }
        return try await Task.detached(priority: .userInitiated) {
            let pedido = VNRecognizeTextRequest()
            pedido.recognitionLevel = .accurate
            pedido.recognitionLanguages = OCR.idiomas
            pedido.usesLanguageCorrection = true
            try VNImageRequestHandler(cgImage: imagem, options: [:]).perform([pedido])
            return (pedido.results ?? []).compactMap { observacao -> LinhaOCR? in
                guard let candidato = observacao.topCandidates(1).first else { return nil }
                // O Vision usa origem embaixo à esquerda; LinhaOCR usa origem em cima à esquerda.
                let caixa = observacao.boundingBox
                return LinhaOCR(
                    texto: candidato.string,
                    x: caixa.minX,
                    y: 1 - caixa.maxY,
                    largura: caixa.width,
                    altura: caixa.height,
                    confianca: Double(candidato.confidence)
                )
            }
        }.value
    }
}
