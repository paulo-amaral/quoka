import SwiftUI
import PDFKit
import QuokaCore

/// OCR das páginas sem texto. O texto reconhecido vira uma camada invisível no PDF, trocando cada página
/// pela versão nova dentro de `editarPaginas`, então ⌘Z desfaz e o texto sobrevive a salvar e reabrir.
extension DocumentModel {
    func reconhecerTextoOCR() {
        guard let alvo = document, ocrTarefa == nil else { return }
        let pendentes = OCR.paginasSemTexto((0..<alvo.pageCount).map { alvo.page(at: $0)?.string ?? "" })
        guard !pendentes.isEmpty else {
            avisoOCR("Todas as páginas já têm texto. Nada para reconhecer.")
            return
        }

        ocrProgresso = 0
        tituloProgresso = "Reconhecendo texto…"
        ocrTarefa = Task { [self] in
            var lidas: [Int: [LinhaOCR]] = [:]
            var falhas = 0
            for (n, indice) in pendentes.enumerated() {
                guard !Task.isCancelled, let pagina = alvo.page(at: indice) else { break }
                do {
                    lidas[indice] = try await ReconhecimentoTexto.linhas(de: pagina)
                } catch {
                    falhas += 1
                }
                ocrProgresso = OCR.progresso(concluidas: n + 1, total: pendentes.count)
            }

            // O documento pode ter sido trocado enquanto lia: nesse caso, o resultado não vale.
            guard document === alvo else { return }
            let cancelado = Task.isCancelled
            ocrProgresso = nil
            ocrTarefa = nil

            let comTexto = lidas.filter { OCR.temTexto(OCR.textoDaPagina($0.value)) }
            var gravou = false
            if !comTexto.isEmpty {
                gravou = editarPaginas { doc in
                    var trocou = false
                    for indice in comTexto.keys.sorted() {
                        guard let original = doc.page(at: indice),
                              let nova = CamadaTexto.paginaComTexto(substituindo: original, linhas: comTexto[indice] ?? []) else { continue }
                        doc.removePage(at: indice)
                        doc.insert(nova, at: indice)
                        trocou = true
                    }
                    return trocou
                }
            }

            if !gravou && !comTexto.isEmpty {
                avisoOCR("Não consegui gravar o texto reconhecido no PDF. O documento não foi alterado.")
            } else if cancelado {
                avisoOCR("O reconhecimento foi cancelado. As páginas já lidas ganharam texto.")
            } else if comTexto.isEmpty {
                avisoOCR("Não encontrei texto nas páginas sem texto.")
            } else if falhas > 0 {
                avisoOCR("Não consegui ler \(falhas) página(s).")
            }
        }
    }

    /// Aviso do OCR: título próprio, para não aparecer como "Arquivo indisponível".
    private func avisoOCR(_ texto: String) {
        aviso = texto
        avisoTitulo = "Reconhecimento de texto"
    }

    func cancelarOCR() {
        ocrTarefa?.cancel()
    }
}
