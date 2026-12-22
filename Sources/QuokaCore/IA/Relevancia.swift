import Foundation

/// Escolhe os trechos mais úteis para uma pergunta, por palavras-chave (BM25, sem embeddings).
public enum Relevancia {
    static let k1 = 1.2
    static let b = 0.75

    static let palavrasVazias: Set<String> = [
        "que", "para", "com", "uma", "por", "dos", "das", "nos", "nas", "ele", "ela",
        "como", "mais", "mas", "foi", "ser", "tem", "sobre", "isso", "esta", "este",
        "pelo", "pela", "quando", "onde", "qual", "quais", "seu", "sua", "entre",
        "pode", "sao", "the", "and", "of", "ter", "ao", "aos"
    ]

    /// Palavras em minúsculas, sem acento, com 3 letras ou mais e sem palavras vazias.
    public static func tokens(_ texto: String) -> [String] {
        let base = texto.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_BR"))
        var saida: [String] = []
        var atual = ""
        func fechar() {
            if atual.count >= 3 && !palavrasVazias.contains(atual) { saida.append(atual) }
            atual = ""
        }
        for caractere in base {
            if caractere.isLetter || caractere.isNumber { atual.append(caractere) } else { fechar() }
        }
        fechar()
        return saida
    }

    /// Vários documentos: cada um recebe a mesma parte do orçamento, para um PDF longo não esconder os outros.
    public static func selecionarPorDocumento(consulta: String, grupos: [[Trecho]], orcamento: Int) -> [Trecho] {
        let cheios = grupos.filter { !$0.isEmpty }
        guard !cheios.isEmpty else { return [] }
        let parte = orcamento / cheios.count
        return cheios.flatMap { selecionar(consulta: consulta, trechos: $0, orcamento: parte) }
    }

    /// Devolve trechos em ordem de página, cabendo no orçamento de caracteres.
    /// Sem nenhuma palavra da pergunta nos trechos, devolve lista vazia (o modelo dirá que não encontrou).
    /// Se a pergunta só tiver palavras vazias, devolve o começo do documento.
    public static func selecionar(consulta: String, trechos: [Trecho], orcamento: Int) -> [Trecho] {
        guard !trechos.isEmpty, orcamento > 0 else { return [] }
        let termos = Set(tokens(consulta))
        let documentos = trechos.map { tokens($0.texto) }

        var ordem: [Int]
        if termos.isEmpty {
            ordem = Array(trechos.indices)
        } else {
            let n = Double(documentos.count)
            let media = max(documentos.map { Double($0.count) }.reduce(0, +) / n, 1)
            var frequenciaDocumento: [String: Double] = [:]
            for documento in documentos {
                for termo in Set(documento) where termos.contains(termo) {
                    frequenciaDocumento[termo, default: 0] += 1
                }
            }
            var pontos: [(indice: Int, nota: Double)] = []
            for (indice, documento) in documentos.enumerated() {
                var nota = 0.0
                for termo in termos {
                    let f = Double(documento.filter { $0 == termo }.count)
                    guard f > 0, let df = frequenciaDocumento[termo] else { continue }
                    let idf = log(1 + (n - df + 0.5) / (df + 0.5))
                    nota += idf * f * (k1 + 1) / (f + k1 * (1 - b + b * Double(documento.count) / media))
                }
                if nota > 0 { pontos.append((indice, nota)) }
            }
            ordem = pontos.sorted { $0.nota != $1.nota ? $0.nota > $1.nota : $0.indice < $1.indice }.map(\.indice)
        }

        var usados = 0
        var escolhidos: [Int] = []
        for indice in ordem {
            let tamanho = trechos[indice].texto.count
            guard usados + tamanho <= orcamento else { continue }
            escolhidos.append(indice)
            usados += tamanho
        }
        return escolhidos.sorted().map { trechos[$0] }
    }
}
