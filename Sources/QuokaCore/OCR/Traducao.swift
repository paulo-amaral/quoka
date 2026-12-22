import Foundation

/// Idioma para onde traduzir. O código segue o padrão BCP 47, como o framework de tradução espera.
public struct IdiomaDestino: Equatable, Hashable, Sendable {
    public let codigo: String
    public let nome: String

    public init(codigo: String, nome: String) {
        self.codigo = codigo
        self.nome = nome
    }

    public static let todos: [IdiomaDestino] = [
        IdiomaDestino(codigo: "pt-BR", nome: "Português (Brasil)"),
        IdiomaDestino(codigo: "en", nome: "Inglês"),
        IdiomaDestino(codigo: "es", nome: "Espanhol"),
        IdiomaDestino(codigo: "fr", nome: "Francês"),
        IdiomaDestino(codigo: "de", nome: "Alemão"),
        IdiomaDestino(codigo: "it", nome: "Italiano"),
    ]
}

/// Prepara o texto que vai para o tradutor do sistema (offline).
public enum Traducao {
    /// Limite de caracteres por pedido. Textos maiores são cortados e o painel avisa.
    public static let limite = 5000

    public struct Preparado: Equatable, Sendable {
        public let texto: String
        public let cortado: Bool
    }

    /// Tira espaços das pontas e corta no limite, sem quebrar no meio de um caractere.
    /// Devolve nil quando não há nada para traduzir.
    public static func preparar(_ texto: String, limite: Int = Traducao.limite) -> Preparado? {
        let limpo = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpo.isEmpty, limite > 0 else { return nil }
        guard limpo.count > limite else { return Preparado(texto: limpo, cortado: false) }
        let fim = limpo.index(limpo.startIndex, offsetBy: limite)
        return Preparado(texto: String(limpo[..<fim]), cortado: true)
    }

    /// Idioma de destino a partir do código salvo, ou o primeiro da lista se o código não existir.
    public static func destino(codigo: String?) -> IdiomaDestino {
        IdiomaDestino.todos.first { $0.codigo == codigo } ?? IdiomaDestino.todos[0]
    }
}
