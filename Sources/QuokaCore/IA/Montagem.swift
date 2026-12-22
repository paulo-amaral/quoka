import Foundation

/// Monta as instruções enviadas aos modelos. Regras em português, fixas e testadas.
public enum Montagem {
    public static let regrasPergunta = """
    Você responde perguntas sobre um documento PDF.
    Responda somente com base nos trechos fornecidos.
    Cite a página de cada informação no formato (p. N).
    Se os trechos não tiverem a resposta, diga que não encontrou a informação no documento.
    Responda no idioma do documento; se não for possível identificar, use português do Brasil.
    """

    public static let regrasResumo = """
    Você resume documentos PDF.
    Use somente os trechos fornecidos. Escreva em tópicos curtos, com no máximo 8 tópicos.
    Cite a página de cada tópico no formato (p. N).
    Responda no idioma do documento; se não for possível identificar, use português do Brasil.
    """

    /// Trechos com o número da página em cada um, para o modelo poder citar.
    public static func contexto(_ trechos: [Trecho]) -> String {
        trechos.map { "[p. \($0.pagina)]\n\($0.texto)" }.joined(separator: "\n\n")
    }

    public static func pergunta(_ pergunta: String, trechos: [Trecho]) -> Prompt {
        let corpo = trechos.isEmpty
            ? "Nenhum trecho do documento corresponde a esta pergunta."
            : "Trechos do documento:\n\n" + contexto(trechos)
        return Prompt(sistema: regrasPergunta,
                      usuario: corpo + "\n\nPergunta: " + pergunta.trimmingCharacters(in: .whitespacesAndNewlines))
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
