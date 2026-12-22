import SwiftUI
import PDFKit
import QuokaCore

/// OCR das páginas sem texto. Guarda o texto reconhecido em `camadaOCR`, que a IA usa.
/// O PDF não é alterado nesta versão, então não entra no desfazer.
extension DocumentModel {
    func reconhecerTextoOCR() {
        guard let alvo = document, ocrTarefa == nil else { return }
        let pendentes = OCR.paginasSemTexto((0..<alvo.pageCount).map { alvo.page(at: $0)?.string ?? "" })
        guard !pendentes.isEmpty else {
            aviso = "Todas as páginas já têm texto. Nada para reconhecer."
            return
        }

        ocrProgresso = 0
        ocrTarefa = Task { [self] in
            var lidas: [Int: String] = [:]
            var falhas = 0
            for (n, indice) in pendentes.enumerated() {
                guard !Task.isCancelled, let pagina = alvo.page(at: indice) else { break }
                do {
                    lidas[indice] = OCR.textoDaPagina(try await ReconhecimentoTexto.linhas(de: pagina))
                } catch {
                    falhas += 1
                }
                ocrProgresso = OCR.progresso(concluidas: n + 1, total: pendentes.count)
            }

            // O documento pode ter sido trocado enquanto lia: nesse caso, o resultado não vale.
            guard document === alvo else { return }
            let cancelado = Task.isCancelled
            camadaOCR.merge(lidas) { _, novo in novo }
            ocrProgresso = nil
            ocrTarefa = nil

            if cancelado {
                aviso = "O reconhecimento foi cancelado. As páginas já lidas continuam disponíveis para a IA."
            } else if lidas.values.allSatisfy({ !OCR.temTexto($0) }) {
                aviso = "Não encontrei texto nas páginas sem texto."
            } else if falhas > 0 {
                aviso = "Não consegui ler \(falhas) página(s)."
            }
        }
    }

    func cancelarOCR() {
        ocrTarefa?.cancel()
    }
}
