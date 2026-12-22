import Foundation

/// Um pedaço de texto de uma página. `pagina` começa em 1, como no PDF que o usuário vê.
public struct Trecho: Equatable, Sendable {
    public let pagina: Int
    public let texto: String
    /// Nome do documento, quando a pergunta vale para várias abas abertas.
    public let documento: String?

    public init(pagina: Int, texto: String, documento: String? = nil) {
        self.pagina = pagina
        self.texto = texto
        self.documento = documento
    }
}

public enum Trechos {
    /// Converte o texto de cada página em trechos. Páginas longas são divididas em partes
    /// de até `tamanhoMaximo` caracteres, sempre em fronteira de palavra.
    public static func porPagina(_ paginas: [String], tamanhoMaximo: Int = 1200) -> [Trecho] {
        var saida: [Trecho] = []
        for (indice, bruto) in paginas.enumerated() {
            let palavras = bruto.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            guard !palavras.isEmpty else { continue }
            var atual = ""
            for palavra in palavras {
                let candidato = atual.isEmpty ? palavra : atual + " " + palavra
                if candidato.count > tamanhoMaximo && !atual.isEmpty {
                    saida.append(Trecho(pagina: indice + 1, texto: atual))
                    atual = palavra
                } else {
                    atual = candidato
                }
            }
            if !atual.isEmpty { saida.append(Trecho(pagina: indice + 1, texto: atual)) }
        }
        return saida
    }
}
