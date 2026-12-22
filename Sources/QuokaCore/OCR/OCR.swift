import Foundation

/// Uma linha reconhecida pelo OCR. A caixa vem normalizada de 0 a 1, com origem no canto superior esquerdo.
public struct LinhaOCR: Equatable, Sendable {
    public let texto: String
    public let x: Double
    public let y: Double
    public let largura: Double
    public let altura: Double
    public let confianca: Double

    public init(texto: String, x: Double, y: Double, largura: Double, altura: Double, confianca: Double = 1) {
        self.texto = texto
        self.x = x
        self.y = y
        self.largura = largura
        self.altura = altura
        self.confianca = confianca
    }
}

/// Retângulo em pontos da página, com origem no canto superior esquerdo.
public struct CaixaPagina: Equatable, Sendable {
    public let x: Double
    public let y: Double
    public let largura: Double
    public let altura: Double

    public init(x: Double, y: Double, largura: Double, altura: Double) {
        self.x = x
        self.y = y
        self.largura = largura
        self.altura = altura
    }
}

/// Lógica pura do OCR: quais páginas precisam dele, ordem de leitura e conversão de caixas.
public enum OCR {
    /// Idiomas pedidos ao reconhecedor, na ordem de preferência.
    public static let idiomas = ["pt-BR", "en-US"]

    /// Página sem texto útil: vazia ou só com espaços.
    public static func temTexto(_ texto: String) -> Bool {
        !texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Índices (começando em 0) das páginas que ainda não têm texto.
    public static func paginasSemTexto(_ textos: [String]) -> [Int] {
        textos.indices.filter { !temTexto(textos[$0]) }
    }

    /// Texto que a IA deve usar: o do OCR quando existe, senão o texto nativo da página.
    public static func textoParaIA(nativo: String, ocr: String?) -> String {
        if let ocr, temTexto(ocr) { return ocr }
        return nativo
    }

    /// Ordena as linhas em ordem de leitura: de cima para baixo e da esquerda para a direita.
    /// Linhas que se sobrepõem na vertical (mais da metade da altura) contam como a mesma linha.
    public static func ordenarLinhas(_ linhas: [LinhaOCR]) -> [LinhaOCR] {
        let vazias = linhas.filter { temTexto($0.texto) }
        let topoOrdenado = vazias.sorted { $0.y < $1.y }

        var grupos: [[LinhaOCR]] = []
        for linha in topoOrdenado {
            if let indice = grupos.lastIndex(where: { mesmaLinha($0, linha) }) {
                grupos[indice].append(linha)
            } else {
                grupos.append([linha])
            }
        }

        return grupos
            .map { $0.sorted { $0.x < $1.x } }
            .sorted { ($0.first?.y ?? 0) < ($1.first?.y ?? 0) }
            .flatMap { $0 }
    }

    /// Texto da página: uma linha por linha reconhecida, na ordem de leitura.
    public static func textoDaPagina(_ linhas: [LinhaOCR]) -> String {
        ordenarLinhas(linhas).map { $0.texto.trimmingCharacters(in: .whitespaces) }.joined(separator: "\n")
    }

    /// Converte uma caixa do Vision (normalizada, origem embaixo à esquerda) em pontos da página, origem em cima à esquerda.
    public static func caixaParaPagina(
        x: Double, y: Double, largura: Double, altura: Double,
        paginaLargura: Double, paginaAltura: Double
    ) -> CaixaPagina {
        CaixaPagina(
            x: x * paginaLargura,
            y: (1 - y - altura) * paginaAltura,
            largura: largura * paginaLargura,
            altura: altura * paginaAltura
        )
    }

    /// Tamanho de fonte que faz um texto medido com `tamanhoBase` ocupar `larguraAlvo`.
    /// Devolve no mínimo 1, para o texto invisível nunca ficar com fonte zero.
    public static func tamanhoFonte(larguraAlvo: Double, larguraMedida: Double, tamanhoBase: Double) -> Double {
        guard larguraMedida > 0, larguraAlvo > 0, tamanhoBase > 0 else { return 1 }
        return max(1, tamanhoBase * larguraAlvo / larguraMedida)
    }

    /// Fração concluída para a barra de progresso, de 0 a 1.
    public static func progresso(concluidas: Int, total: Int) -> Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(concluidas) / Double(total)))
    }

    private static func mesmaLinha(_ grupo: [LinhaOCR], _ linha: LinhaOCR) -> Bool {
        guard let topo = grupo.map(\.y).min(), let base = grupo.map({ $0.y + $0.altura }).max() else { return false }
        let sobreposicao = min(base, linha.y + linha.altura) - max(topo, linha.y)
        let menor = min(base - topo, linha.altura)
        guard menor > 0 else { return false }
        return sobreposicao / menor > 0.5
    }
}
