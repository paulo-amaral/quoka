import Foundation

/// Monta as instruções enviadas aos modelos. Regras em português, fixas e testadas.
public enum Montagem {
    /// A resposta aparece num painel de texto simples, que não formata Markdown: por isso o pedido de texto corrido.
    static let regrasFormato = """
    Escreva em texto simples, em parágrafos curtos. A resposta aparece num painel que mostra o texto como está \
    e não formata Markdown, então não use #, **, tabelas nem blocos de código. Para uma lista, comece cada item \
    numa linha nova com "• ".
    """

    public static let regrasPergunta = """
    Você responde perguntas sobre um documento PDF.
    Responda somente com base nos trechos fornecidos.
    Cite a página de cada informação no formato (p. N).
    Se os trechos não tiverem a resposta, diga que não encontrou a informação no documento.
    Responda no idioma do documento; se não for possível identificar, use português do Brasil.
    """ + "\n" + regrasFormato

    public static let regrasVarios = """
    Você responde perguntas sobre vários documentos PDF abertos ao mesmo tempo.
    Responda somente com base nos trechos fornecidos. Cada trecho começa com o nome do documento e a página.
    Cite cada informação no formato (Nome, p. N), com o nome escrito exatamente como na lista de documentos.
    Quando os documentos discordarem, diga o que cada um afirma.
    Se os trechos não tiverem a resposta, diga que não encontrou a informação nos documentos.
    Responda no idioma dos documentos; se não for possível identificar, use português do Brasil.
    """ + "\n" + regrasFormato

    public static let regrasResumo = """
    Você resume documentos PDF.
    Use somente os trechos fornecidos. Escreva em tópicos curtos, com no máximo 8 tópicos.
    Cite a página de cada tópico no formato (p. N).
    Responda no idioma do documento; se não for possível identificar, use português do Brasil.
    """ + "\n" + regrasFormato

    /// Trechos com o número da página em cada um, para o modelo poder citar.
    public static func contexto(_ trechos: [Trecho]) -> String {
        trechos.map { trecho in
            let rotulo = trecho.documento.map { "\($0), p. \(trecho.pagina)" } ?? "p. \(trecho.pagina)"
            return "[\(rotulo)]\n\(trecho.texto)"
        }.joined(separator: "\n\n")
    }

    public static func pergunta(_ pergunta: String, trechos: [Trecho]) -> Prompt {
        let corpo = trechos.isEmpty
            ? "Nenhum trecho do documento corresponde a esta pergunta."
            : "Trechos do documento:\n\n" + contexto(trechos)
        return Prompt(sistema: regrasPergunta,
                      usuario: corpo + "\n\nPergunta: " + pergunta.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Pergunta sobre várias abas. `documentos` são os nomes já sem repetição (ver `nomesUnicos`).
    public static func perguntaVarios(_ pergunta: String, documentos: [String], trechos: [Trecho]) -> Prompt {
        let corpo = trechos.isEmpty
            ? "Nenhum trecho dos documentos corresponde a esta pergunta."
            : "Trechos dos documentos:\n\n" + contexto(trechos)
        return Prompt(sistema: regrasVarios,
                      usuario: "Documentos abertos: " + documentos.joined(separator: "; ") + "\n\n" + corpo
                        + "\n\nPergunta: " + pergunta.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Dois arquivos com o mesmo nome viram "Nome" e "Nome (2)", para a citação apontar para um só.
    public static func nomesUnicos(_ nomes: [String]) -> [String] {
        var contagem: [String: Int] = [:]
        return nomes.map { nome in
            contagem[nome, default: 0] += 1
            let vez = contagem[nome]!
            return vez == 1 ? nome : "\(nome) (\(vez))"
        }
    }

    public static func resumo(_ trechos: [Trecho]) -> Prompt {
        Prompt(sistema: regrasResumo, usuario: "Trechos do documento:\n\n" + contexto(trechos))
    }

    public static func resumoFinal(_ parciais: [String]) -> Prompt {
        Prompt(sistema: regrasResumo,
               usuario: "Junte os resumos parciais abaixo em um único resumo em tópicos, sem repetir itens:\n\n"
                + parciais.joined(separator: "\n\n---\n\n"))
    }
}
