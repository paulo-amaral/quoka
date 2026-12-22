import Foundation
import PDFKit
import QuokaCore

extension DocumentModel {
    /// Texto de cada página escolhida, já dividido em trechos. O número é a página real (começa em 1).
    func trechosDoDocumento(paginas indices: [Int]? = nil) -> [Trecho] {
        guard let document else { return [] }
        let alvo = indices ?? Array(0..<document.pageCount)
        return alvo.flatMap { indice -> [Trecho] in
            let texto = OCR.textoParaIA(nativo: document.page(at: indice)?.string ?? "", ocr: camadaOCR[indice])
            return Trechos.porPagina([texto]).map { Trecho(pagina: indice + 1, texto: $0.texto) }
        }
    }

    func perguntarIA() {
        let texto = ia.pergunta.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !texto.isEmpty else { painelIAVisivel = true; ia.avisar("Escreva uma pergunta sobre o documento."); return }
        ia.pergunta = ""
        perguntar(exibido: texto, enviado: texto)
    }

    /// Pergunta sobre o trecho selecionado no PDF. A bolha mostra só a pergunta; o pedido leva o trecho.
    func perguntarSobreSelecao(_ pergunta: String) {
        let trecho = textoSelecionado()
        painelIAVisivel = true
        guard !trecho.isEmpty else { ia.avisar("Selecione um trecho no PDF primeiro."); return }
        perguntar(exibido: pergunta, enviado: "\(pergunta)\n\nTrecho selecionado:\n\"\(trecho)\"")
    }

    private func perguntar(exibido: String, enviado: String) {
        painelIAVisivel = true
        guard document != nil else { ia.avisar("Abra um PDF primeiro."); return }
        let trechos = trechosDoDocumento()
        guard !trechos.isEmpty else { ia.avisar(ErroIA.semTexto.mensagem); return }

        ia.iniciar(pergunta: exibido) { controle in
            let provedor = try await Disponibilidade.escolherProvedor()
            controle.marcarUsado(provedor.tipo)
            let escolhidos = Relevancia.selecionar(
                consulta: enviado,
                trechos: trechos,
                orcamento: provedor.orcamentoCaracteres - 1500
            )
            let prompt = Montagem.pergunta(enviado, trechos: escolhidos)
            for try await parte in provedor.transmitir(prompt) {
                try Task.checkCancellation()
                controle.acrescentar(parte)
            }
            guard !controle.textoAtual.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw ErroIA.respostaVazia
            }
        }
    }

    /// Resume o documento inteiro ou só as páginas selecionadas no modo Organizar (⌥⌘O).
    func resumirIA(paginasSelecionadas: Bool) {
        painelIAVisivel = true
        guard document != nil else { ia.avisar("Abra um PDF primeiro."); return }
        var indices: [Int]?
        if paginasSelecionadas {
            let escolhidas = selecao.ordenadas
            guard !escolhidas.isEmpty else {
                ia.avisar("Selecione páginas no modo Organizar (⌥⌘O) antes de pedir o resumo delas.")
                return
            }
            indices = escolhidas
        }
        let trechos = trechosDoDocumento(paginas: indices)
        guard !trechos.isEmpty else { ia.avisar(ErroIA.semTexto.mensagem); return }

        ia.iniciar(pergunta: paginasSelecionadas ? "Resumir as páginas selecionadas" : "Resumir o documento") { controle in
            let provedor = try await Disponibilidade.escolherProvedor()
            controle.marcarUsado(provedor.tipo)
            let resumo = try await Resumidor.resumir(trechos, provedor: provedor)
            controle.definir(resumo)
        }
    }
}
