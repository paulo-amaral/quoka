import Foundation

/// Pedaço de resposta: texto comum ou referência de página ("p. 12") que vira link.
public enum Segmento: Equatable, Sendable {
    case texto(String)
    case pagina(Int)
}

public enum Citacoes {
    static let prefixos = ["págs. ", "pág. ", "págs.", "pág.", "p. ", "p."]

    /// Separa a resposta em texto e referências de página. Aceita "p. 12", "p.12", "pág. 12", "págs. 3".
    public static func segmentos(_ texto: String) -> [Segmento] {
        let caracteres = Array(texto)
        var saida: [Segmento] = []
        var buffer = ""
        var i = 0
        while i < caracteres.count {
            if let (paginaNumero, tamanho) = referencia(caracteres, em: i) {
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
