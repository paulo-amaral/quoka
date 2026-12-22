import AppKit
import PDFKit
import Vision
import QuokaCore

/// Adaptador do Vision: desenha a página e lê o texto dela. Fica fora da lógica pura do Core.
enum ReconhecimentoTexto {
    /// Lê uma página como aparece na tela (já girada). Desenha em escala 2x, para o reconhecimento ser mais preciso.
    /// As caixas devolvidas são normalizadas sobre essa imagem; `CamadaTexto` converte de volta para a mídia.
    static func linhas(de pagina: PDFPage) async throws -> [LinhaOCR] {
        try await ler(pagina, comRetangulos: false).linhas
    }

    /// Texto e retângulos (bordas de caixas) da página, numa passada só sobre a mesma imagem. Usado na detecção de campos.
    static func linhasERetangulos(de pagina: PDFPage) async throws -> (linhas: [LinhaOCR], retangulos: [RetanguloDetectado]) {
        try await ler(pagina, comRetangulos: true)
    }

    private static func ler(_ pagina: PDFPage, comRetangulos: Bool) async throws
        -> (linhas: [LinhaOCR], retangulos: [RetanguloDetectado]) {
        let tela = CamadaTexto.tamanhoNaTela(de: pagina)
        let alvo = NSSize(width: tela.width * 2, height: tela.height * 2)
        guard let imagem = pagina.thumbnail(of: alvo, for: .mediaBox).cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return ([], [])
        }
        return try await Task.detached(priority: .userInitiated) { () throws -> (linhas: [LinhaOCR], retangulos: [RetanguloDetectado]) in
            let texto = VNRecognizeTextRequest()
            texto.recognitionLevel = .accurate
            texto.recognitionLanguages = OCR.idiomas
            texto.usesLanguageCorrection = true
            // Contornos, e não VNDetectRectanglesRequest: este perde traços finos (sublinhados de 1 pt, quadrados de 12 pt).
            // Os contornos de letras também vêm; o Core descarta os que ficam dentro do texto.
            let caixas = VNDetectContoursRequest()
            caixas.detectsDarkOnLight = true
            caixas.contrastAdjustment = 1
            caixas.maximumImageDimension = 2048
            try VNImageRequestHandler(cgImage: imagem, options: [:]).perform(comRetangulos ? [texto, caixas] : [texto])

            // O Vision usa origem embaixo à esquerda; o Core usa origem em cima à esquerda.
            let linhas = (texto.results ?? []).compactMap { observacao -> LinhaOCR? in
                guard let candidato = observacao.topCandidates(1).first else { return nil }
                let caixa = observacao.boundingBox
                return LinhaOCR(texto: candidato.string, x: caixa.minX, y: 1 - caixa.maxY,
                                largura: caixa.width, altura: caixa.height, confianca: Double(candidato.confidence))
            }
            let retangulos: [RetanguloDetectado] = comRetangulos ? (caixas.results?.first?.topLevelContours ?? []).map { contorno in
                let caixa = contorno.normalizedPath.boundingBox
                return RetanguloDetectado(x: caixa.minX, y: 1 - caixa.maxY, largura: caixa.width, altura: caixa.height)
            } : []
            return (linhas: linhas, retangulos: retangulos)
        }.value
    }
}
