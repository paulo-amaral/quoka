import Foundation

/// Geometria e textos de marcar páginas (números, marca d'água, carimbos, cabeçalho e rodapé).
/// Coordenadas da tela: origem em cima à esquerda, em pontos. O app converte para a mídia do PDF.
public enum Marcas {
    /// Distância das bordas da página para números e cabeçalho/rodapé.
    public static let margem = 36.0

    /// Índices (0-based) das páginas que recebem a marca. Texto vazio quer dizer todas.
    public static func paginas(_ texto: String, total: Int) throws -> [Int] {
        guard !texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return Array(0..<max(total, 0)) }
        return try IntervaloPaginas.paginas(texto, total: total)
    }

    /// Canto de cima à esquerda de uma marca centralizada na página.
    public static func centro(paginaLargura: Double, paginaAltura: Double, larguraMarca: Double, alturaMarca: Double) -> (x: Double, y: Double) {
        ((paginaLargura - larguraMarca) / 2, (paginaAltura - alturaMarca) / 2)
    }

    /// Canto de cima à esquerda de cada marca de uma grade que cobre a página, com espaço entre elas.
    /// A grade fica centralizada. Tamanho zero ou negativo devolve lista vazia.
    public static func mosaico(paginaLargura: Double, paginaAltura: Double, larguraMarca: Double, alturaMarca: Double, espaco: Double = 72) -> [(x: Double, y: Double)] {
        guard larguraMarca > 0, alturaMarca > 0 else { return [] }
        let passoX = larguraMarca + espaco
        let passoY = alturaMarca + espaco
        let colunas = max(1, Int((paginaLargura + espaco) / passoX))
        let linhas = max(1, Int((paginaAltura + espaco) / passoY))
        let sobraX = paginaLargura - (Double(colunas) * passoX - espaco)
        let sobraY = paginaAltura - (Double(linhas) * passoY - espaco)
        var pontos: [(x: Double, y: Double)] = []
        for linha in 0..<linhas {
            for coluna in 0..<colunas {
                pontos.append((sobraX / 2 + Double(coluna) * passoX, sobraY / 2 + Double(linha) * passoY))
            }
        }
        return pontos
    }

    /// Número exibido de uma página: o índice (0-based) somado à numeração inicial.
    public static func numero(indice: Int, inicial: Int) -> Int {
        indice + inicial
    }

    /// Troca as variáveis {pagina}, {total}, {data} e {arquivo}. Variável desconhecida fica como está.
    public static func preencher(_ modelo: String, pagina: Int, total: Int, data: String, arquivo: String) -> String {
        modelo
            .replacingOccurrences(of: "{pagina}", with: "\(pagina)")
            .replacingOccurrences(of: "{total}", with: "\(total)")
            .replacingOccurrences(of: "{data}", with: data)
            .replacingOccurrences(of: "{arquivo}", with: arquivo)
    }

    /// Data curta no formato brasileiro, dd/MM/aaaa.
    public static func dataCurta(_ data: Date) -> String {
        let formatador = DateFormatter()
        formatador.locale = Locale(identifier: "pt_BR")
        formatador.dateFormat = "dd/MM/yyyy"
        return formatador.string(from: data)
    }
}

/// Posição do número ou do cabeçalho/rodapé na página.
public enum PosicaoMarca: String, CaseIterable, Sendable {
    case cimaEsquerda, cimaCentro, cimaDireita
    case baixoEsquerda, baixoCentro, baixoDireita

    public var rotulo: String {
        switch self {
        case .cimaEsquerda: return "Em cima, à esquerda"
        case .cimaCentro: return "Em cima, no centro"
        case .cimaDireita: return "Em cima, à direita"
        case .baixoEsquerda: return "Embaixo, à esquerda"
        case .baixoCentro: return "Embaixo, no centro"
        case .baixoDireita: return "Embaixo, à direita"
        }
    }

    /// Canto de cima à esquerda de uma marca de tamanho dado, a `Marcas.margem` das bordas.
    public func origem(paginaLargura: Double, paginaAltura: Double, larguraMarca: Double, alturaMarca: Double) -> (x: Double, y: Double) {
        let m = Marcas.margem
        let x: Double
        switch self {
        case .cimaEsquerda, .baixoEsquerda: x = m
        case .cimaCentro, .baixoCentro: x = (paginaLargura - larguraMarca) / 2
        case .cimaDireita, .baixoDireita: x = paginaLargura - m - larguraMarca
        }
        let emCima = self == .cimaEsquerda || self == .cimaCentro || self == .cimaDireita
        let y = emCima ? m : paginaAltura - m - alturaMarca
        return (x, y)
    }
}

/// Formato do número de página.
public enum FormatoNumero: String, CaseIterable, Sendable {
    case simples, deTotal, pagina

    public var rotulo: String {
        switch self {
        case .simples: return "1"
        case .deTotal: return "1 de N"
        case .pagina: return "Página 1"
        }
    }

    public func texto(numero: Int, total: Int) -> String {
        switch self {
        case .simples: return "\(numero)"
        case .deTotal: return "\(numero) de \(total)"
        case .pagina: return "Página \(numero)"
        }
    }
}

/// Carimbos prontos. O texto é o que aparece no PDF.
public enum CarimboPronto: String, CaseIterable, Sendable {
    case aprovado, rascunho, confidencial, pago, data

    public var rotulo: String {
        switch self {
        case .aprovado: return "Aprovado"
        case .rascunho: return "Rascunho"
        case .confidencial: return "Confidencial"
        case .pago: return "Pago"
        case .data: return "Data de hoje"
        }
    }

    public func texto(hoje: Date) -> String {
        switch self {
        case .aprovado: return "APROVADO"
        case .rascunho: return "RASCUNHO"
        case .confidencial: return "CONFIDENCIAL"
        case .pago: return "PAGO"
        case .data: return Marcas.dataCurta(hoje)
        }
    }
}

/// Metadados do PDF (Arquivo > Propriedades). Campo vazio vira nil, e o PDF fica sem aquele campo.
public enum Metadados {
    public static func valor(_ texto: String) -> String? {
        let limpo = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        return limpo.isEmpty ? nil : limpo
    }

    /// Palavras-chave separadas por vírgula, sem espaços nas pontas e sem itens vazios.
    public static func palavrasChave(_ texto: String) -> [String] {
        texto.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}
