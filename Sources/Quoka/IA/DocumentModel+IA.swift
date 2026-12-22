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

    /// Captura o trecho selecionado no PDF e abre o painel de IA com o chip (A5).
    func prepararPerguntaSobreSelecao() {
        if let selecao = selecaoAtualIA() {
            trechoPendenteIA = selecao
        }
        painelIAVisivel = true
    }

    /// Trecho atualmente selecionado no PDF com o número real da página (começa em 1).
    func selecaoAtualIA() -> TrechoSelecionadoIA? {
        guard let selecao = pdfView?.currentSelection,
              let texto = selecao.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !texto.isEmpty else {
            return nil
        }
        let pagina: Int
        if let doc = document, let primeira = selecao.pages.first {
            pagina = max(1, doc.index(for: primeira) + 1)
        } else {
            pagina = max(1, indicePagina + 1)
        }
        return TrechoSelecionadoIA(pagina: pagina, texto: texto)
    }

    func perguntarIA() {
        let texto = ia.pergunta.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !texto.isEmpty else { painelIAVisivel = true; ia.avisar("Escreva uma pergunta sobre o documento."); return }
        ia.pergunta = ""
        if let chip = trechoPendenteIA {
            trechoPendenteIA = nil
            perguntar(exibido: texto, enviado: "\(texto)\n\nTrecho selecionado (p. \(chip.pagina)):\n\"\(chip.texto)\"")
        } else {
            perguntar(exibido: texto, enviado: texto)
        }
    }

    /// Pergunta sobre o trecho selecionado no PDF. A bolha mostra só a pergunta; o pedido leva o trecho.
    func perguntarSobreSelecao(_ pergunta: String) {
        let trecho = trechoPendenteIA?.texto ?? textoSelecionado()
        painelIAVisivel = true
        guard !trecho.isEmpty else { ia.avisar("Selecione um trecho no PDF primeiro."); return }
        trechoPendenteIA = nil
        perguntar(exibido: pergunta, enviado: "\(pergunta)\n\nTrecho selecionado:\n\"\(trecho)\"")
    }

    private func perguntar(exibido: String, enviado: String) {
        painelIAVisivel = true
        guard let doc = document else { ia.avisar("Abra um PDF primeiro."); return }
        let total = doc.pageCount

        ia.iniciar(pergunta: exibido) { [weak self] controle in
            guard let self else { return }
            let trechos = try await self.coletarTrechos(paginas: nil, total: total, controle: controle)
            guard !trechos.isEmpty else { throw ErroIA.semTexto }
            let provedor = try await Disponibilidade.escolherProvedor()
            controle.marcarUsado(
                provedor.tipo,
                modelo: PreferenciasIA.modeloAtivo(para: provedor.tipo),
                saiDoMac: PreferenciasIA.saiDoMac(provedor.tipo)
            )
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

    /// Coleta os trechos página a página reportando progresso (A9).
    private func coletarTrechos(paginas indices: [Int]?, total: Int, controle: ControladorIA) async throws -> [Trecho] {
        guard let document else { return [] }
        let alvo = indices ?? Array(0..<document.pageCount)
        let totalAlvo = max(1, alvo.count)
        var saida: [Trecho] = []
        for (posicao, indice) in alvo.enumerated() {
            try Task.checkCancellation()
            controle.definirProgresso(atual: posicao + 1, total: totalAlvo)
            let texto = OCR.textoParaIA(nativo: document.page(at: indice)?.string ?? "", ocr: camadaOCR[indice])
            saida.append(contentsOf: Trechos.porPagina([texto]).map { Trecho(pagina: indice + 1, texto: $0.texto) })
            if posicao % 10 == 9 {
                await Task.yield()
            }
        }
        controle.limparProgresso()
        return saida
    }

    /// Resume o documento inteiro ou só as páginas selecionadas no modo Organizar (⌥⌘O).
    func resumirIA(paginasSelecionadas: Bool) {
        painelIAVisivel = true
        guard let doc = document else { ia.avisar("Abra um PDF primeiro."); return }
        var indices: [Int]?
        if paginasSelecionadas {
            let escolhidas = selecao.ordenadas
            guard !escolhidas.isEmpty else {
                ia.avisar("Selecione páginas no modo Organizar (⌥⌘O) antes de pedir o resumo delas.")
                return
            }
            indices = escolhidas
        }

        ia.iniciar(pergunta: paginasSelecionadas ? "Resumir as páginas selecionadas" : "Resumir o documento") { [weak self] controle in
            guard let self else { return }
            let trechos = try await self.coletarTrechos(paginas: indices, total: doc.pageCount, controle: controle)
            guard !trechos.isEmpty else { throw ErroIA.semTexto }
            let provedor = try await Disponibilidade.escolherProvedor()
            controle.marcarUsado(
                provedor.tipo,
                modelo: PreferenciasIA.modeloAtivo(para: provedor.tipo),
                saiDoMac: PreferenciasIA.saiDoMac(provedor.tipo)
            )
            let resumo = try await Resumidor.resumir(trechos, provedor: provedor)
            controle.definir(resumo)
        }
    }
}
