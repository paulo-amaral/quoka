import Foundation

/// Documentos recentes e a última página lida de cada um. Sem AppKit, SwiftUI ou PDFKit.
public struct Leitura: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable {
        public var caminho: String
        /// Índice da página, começando em 0.
        public var ultimaPagina: Int
    }

    public private(set) var itens: [Item] = []
    public let limite: Int

    public init(limite: Int = 10) {
        self.limite = max(1, limite)
    }

    /// Registra a abertura: o arquivo vai para o topo e mantém a última página conhecida.
    public mutating func abriu(_ caminho: String) {
        let pagina = ultimaPagina(de: caminho)
        itens.removeAll { $0.caminho == caminho }
        itens.insert(Item(caminho: caminho, ultimaPagina: pagina), at: 0)
        limitar()
    }

    /// Guarda a página em que o leitor parou. Páginas negativas são ignoradas.
    public mutating func guardouPagina(_ pagina: Int, de caminho: String) {
        guard pagina >= 0 else { return }
        if let i = itens.firstIndex(where: { $0.caminho == caminho }) {
            itens[i].ultimaPagina = pagina
        } else {
            itens.insert(Item(caminho: caminho, ultimaPagina: pagina), at: 0)
            limitar()
        }
    }

    public func ultimaPagina(de caminho: String) -> Int {
        itens.first { $0.caminho == caminho }?.ultimaPagina ?? 0
    }

    public var caminhosRecentes: [String] { itens.map(\.caminho) }

    /// Tira da lista um arquivo que não abre mais (apagado ou movido).
    public mutating func remover(_ caminho: String) {
        itens.removeAll { $0.caminho == caminho }
    }

    public mutating func limpar() {
        itens = []
    }

    private mutating func limitar() {
        if itens.count > limite {
            itens.removeLast(itens.count - limite)
        }
    }
}
