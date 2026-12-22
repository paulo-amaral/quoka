import Foundation

/// Pedaço de resposta: texto comum ou referência de página ("p. 12") que vira link.
public enum Segmento: Equatable, Sendable {
    case texto(String)
    case pagina(Int)
    /// "(Contrato, p. 3)" numa resposta sobre várias abas.
    case paginaDe(documento: String, pagina: Int)
}

public enum Citacoes {
    static let prefixos = ["págs. ", "pág. ", "págs.", "pág.", "p. ", "p."]

    /// Separa a resposta em texto e referências de página. Aceita "p. 12", "p.12", "pág. 12", "págs. 3".
    /// Com `documentos`, reconhece também "Nome, p. 3" para os nomes da lista (o mais longo primeiro).
    public static func segmentos(_ texto: String, documentos: [String] = []) -> [Segmento] {
        let caracteres = Array(texto)
        let nomes = documentos.filter { !$0.isEmpty }.sorted { $0.count > $1.count }.map { Array($0.lowercased()) }
        var saida: [Segmento] = []
        var buffer = ""
        var i = 0
        while i < caracteres.count {
            if let (indiceNome, paginaNumero, tamanho) = referenciaComNome(caracteres, em: i, nomes: nomes) {
                if !buffer.isEmpty { saida.append(.texto(buffer)); buffer = "" }
                saida.append(.paginaDe(documento: String(nomes[indiceNome]).nomeOriginal(em: documentos), pagina: paginaNumero))
                i += tamanho
            } else if let (paginaNumero, tamanho) = referencia(caracteres, em: i) {
                if !buffer.isEmpty { saida.append(.texto(buffer)); buffer = "" }
                saida.append(.pagina(paginaNumero))
                i += tamanho
            } else {
                buffer.append(caracteres[i])
                i += 1
            }
        }
        if !buffer.isEmpty { saida.append(.texto(buffer)) }
        return saida
    }

    /// Páginas citadas, sem repetir, na ordem em que aparecem.
    public static func paginas(_ texto: String) -> [Int] {
        var vistas: [Int] = []
        for segmento in segmentos(texto) {
            if case .pagina(let n) = segmento, !vistas.contains(n) { vistas.append(n) }
        }
        return vistas
    }

    /// "Nome, p. N" ou "Nome p. N" começando em `i`.
    private static func referenciaComNome(_ c: [Character], em i: Int, nomes: [[Character]]) -> (Int, Int, Int)? {
        if i > 0, c[i - 1].isLetter || c[i - 1].isNumber { return nil }
        for (indice, nome) in nomes.enumerated() {
            guard i + nome.count <= c.count, String(c[i..<(i + nome.count)]).lowercased() == String(nome) else { continue }
            var j = i + nome.count
            if j < c.count, c[j] == "," { j += 1 }
            while j < c.count, c[j] == " " { j += 1 }
            guard let (pagina, tamanho) = referencia(c, em: j) else { continue }
            return (indice, pagina, j + tamanho - i)
        }
        return nil
    }

    private static func referencia(_ c: [Character], em i: Int) -> (Int, Int)? {
        if i > 0, c[i - 1].isLetter || c[i - 1].isNumber { return nil }
        for prefixo in prefixos {
            let tamanhoPrefixo = prefixo.count
            guard i + tamanhoPrefixo <= c.count else { continue }
            guard String(c[i..<(i + tamanhoPrefixo)]).lowercased() == prefixo else { continue }
            var j = i + tamanhoPrefixo
            var digitos = ""
            while j < c.count, c[j].isNumber, digitos.count < 6 {
                digitos.append(c[j])
                j += 1
            }
            guard let numero = Int(digitos), numero > 0 else { continue }
            return (numero, j - i)
        }
        return nil
    }
}

private extension String {
    /// Devolve o nome como foi passado, não em minúsculas.
    func nomeOriginal(em documentos: [String]) -> String {
        documentos.first { $0.lowercased() == self } ?? self
    }
}

/// Limpa a resposta para o painel, que mostra texto simples: tira marcas de Markdown que o modelo usou mesmo assim.
public enum TextoResposta {
    public static func semMarkdown(_ texto: String) -> String {
        var linhas: [String] = []
        var emBloco = false
        for linhaOriginal in texto.components(separatedBy: "\n") {
            var linha = linhaOriginal
            let aparada = linha.trimmingCharacters(in: .whitespaces)
            if aparada.hasPrefix("```") { emBloco.toggle(); continue }
            if !emBloco {
                if aparada.hasPrefix("#") {
                    linha = String(aparada.drop(while: { $0 == "#" })).trimmingCharacters(in: .whitespaces)
                } else if aparada.hasPrefix("- ") || aparada.hasPrefix("* ") || aparada.hasPrefix("+ ") {
                    let recuo = linha.prefix(while: { $0 == " " })
                    linha = recuo + "• " + aparada.dropFirst(2)
                } else if aparada.allSatisfy({ $0 == "-" || $0 == "*" || $0 == "_" }) && aparada.count >= 3 {
                    continue
                }
                linha = linha.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "")
                    .replacingOccurrences(of: "`", with: "")
            }
            linhas.append(linha)
        }
        return linhas.joined(separator: "\n")
    }
}
