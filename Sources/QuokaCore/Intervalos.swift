import Foundation

/// Erros de entrada de intervalos, com mensagem clara para mostrar ao usuário.
public enum ErroIntervalo: Error, Equatable {
    case vazio
    case invalido(String)
    case foraDoDocumento(numero: Int, total: Int)
    case invertido(String)

    public var mensagem: String {
        switch self {
        case .vazio: return "Digite ao menos uma página, como 1-3, 5."
        case .invalido(let trecho): return "\"\(trecho)\" não é um número de página ou intervalo."
        case .foraDoDocumento(let n, let total): return "A página \(n) não existe. O documento tem \(total) páginas."
        case .invertido(let trecho): return "No intervalo \"\(trecho)\", o primeiro número é maior que o último."
        }
    }
}

/// Interpreta intervalos digitados pelo usuário, como "1-3, 5, 8-10". Os números são de 1 a total.
public enum IntervaloPaginas {
    /// Um grupo por item separado por vírgula, com índices 0-based, em ordem e sem repetição dentro do grupo.
    public static func grupos(_ texto: String, total: Int) throws -> [[Int]] {
        let limpo = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpo.isEmpty else { throw ErroIntervalo.vazio }
        let partes = limpo.replacingOccurrences(of: "–", with: "-").split(separator: ",", omittingEmptySubsequences: false)
        var resultado: [[Int]] = []
        for parte in partes {
            let trecho = parte.trimmingCharacters(in: .whitespaces)
            guard !trecho.isEmpty else { throw ErroIntervalo.invalido(texto) }
            let extremos = trecho.split(separator: "-", omittingEmptySubsequences: false)
            switch extremos.count {
            case 1:
                let n = try numero(extremos[0], total: total, trecho: trecho)
                resultado.append([n - 1])
            case 2:
                let a = try numero(extremos[0], total: total, trecho: trecho)
                let b = try numero(extremos[1], total: total, trecho: trecho)
                guard a <= b else { throw ErroIntervalo.invertido(trecho) }
                resultado.append(Array((a - 1)...(b - 1)))
            default:
                throw ErroIntervalo.invalido(trecho)
            }
        }
        return resultado
    }

    /// Todas as páginas citadas, sem repetição e em ordem.
    public static func paginas(_ texto: String, total: Int) throws -> [Int] {
        Array(Set(try grupos(texto, total: total).flatMap { $0 })).sorted()
    }

    private static func numero(_ trecho: Substring, total: Int, trecho inteiro: String) throws -> Int {
        let texto = trecho.trimmingCharacters(in: .whitespaces)
        guard let n = Int(texto) else { throw ErroIntervalo.invalido(inteiro) }
        guard (1...max(total, 1)).contains(n), total > 0 else {
            throw ErroIntervalo.foraDoDocumento(numero: n, total: total)
        }
        return n
    }
}

/// Planos de divisão: quais páginas (0-based) vão para cada arquivo de saída.
public enum PlanoDivisao {
    /// Blocos de N páginas. A última parte pode ter menos páginas.
    public static func aCadaN(total: Int, n: Int) throws -> [[Int]] {
        guard n >= 1 else { throw ErroIntervalo.invalido("\(n)") }
        guard total > 0 else { return [] }
        return stride(from: 0, to: total, by: n).map { inicio in
            Array(inicio..<min(inicio + n, total))
        }
    }

    /// Um grupo por capítulo. `inicios` são as primeiras páginas (0-based) de cada capítulo.
    /// Páginas antes do primeiro capítulo formam um grupo próprio.
    public static func porCapitulos(inicios: [Int], total: Int) -> [[Int]] {
        let limpos = Array(Set(inicios.filter { (0..<total).contains($0) })).sorted()
        guard !limpos.isEmpty, total > 0 else { return [] }
        var grupos: [[Int]] = []
        if let primeiro = limpos.first, primeiro > 0 {
            grupos.append(Array(0..<primeiro))
        }
        for (i, inicio) in limpos.enumerated() {
            let fim = i + 1 < limpos.count ? limpos[i + 1] : total
            grupos.append(Array(inicio..<fim))
        }
        return grupos
    }
}

/// Critério de página em branco: sem texto e quase sem tinta. O limiar fica aqui, testado.
public enum DetectorBranco {
    /// Proporção de pixels escuros abaixo da qual a página é considerada sem conteúdo visual.
    public static let limiteTinta = 0.002

    public static func ehEmBranco(caracteres: Int, proporcaoTinta: Double) -> Bool {
        caracteres == 0 && proporcaoTinta < limiteTinta
    }
}
