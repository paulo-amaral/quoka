import Foundation

/// Tipo de operação registrada no histórico geral, para o ⌘Z saber o que desfazer.
public enum TipoOperacao: String, Equatable, Sendable {
    case anotacao
    case paginas
}

/// Pilhas de desfazer e refazer genéricas. Guardam estados anteriores (ou o tipo da operação).
public struct Historico<T> {
    private var desfazer_: [T] = []
    private var refazer_: [T] = []

    public init() {}

    public var podeDesfazer: Bool { !desfazer_.isEmpty }
    public var podeRefazer: Bool { !refazer_.isEmpty }
    /// Próximo item que `desfazer(atual:)` devolveria.
    public var topoDesfazer: T? { desfazer_.last }
    /// Próximo item que `refazer(atual:)` devolveria.
    public var topoRefazer: T? { refazer_.last }

    /// Registra um estado anterior a uma mudança nova. Limpa o refazer.
    public mutating func registrar(_ estado: T) {
        desfazer_.append(estado)
        refazer_.removeAll()
    }

    /// Devolve o estado anterior e guarda o `atual` para refazer.
    public mutating func desfazer(atual: T) -> T? {
        guard let anterior = desfazer_.popLast() else { return nil }
        refazer_.append(atual)
        return anterior
    }

    /// Devolve o estado refeito e guarda o `atual` para desfazer.
    public mutating func refazer(atual: T) -> T? {
        guard let proximo = refazer_.popLast() else { return nil }
        desfazer_.append(atual)
        return proximo
    }

    public mutating func limpar() {
        desfazer_.removeAll()
        refazer_.removeAll()
    }
}
