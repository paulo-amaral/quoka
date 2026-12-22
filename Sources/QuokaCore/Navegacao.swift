import Foundation

/// Posição do contador de busca ("1 de N") com volta ao início e ao fim.
public struct CursorBusca: Equatable, Sendable {
    public private(set) var total: Int
    /// Índice do resultado atual, começando em 0. Sem resultados, vale 0.
    public private(set) var indice: Int

    public init(total: Int) {
        self.total = max(0, total)
        self.indice = 0
    }

    public var texto: String {
        total == 0 ? "0 de 0" : "\(indice + 1) de \(total)"
    }

    public mutating func proximo() {
        guard total > 0 else { return }
        indice = (indice + 1) % total
    }

    public mutating func anterior() {
        guard total > 0 else { return }
        indice = (indice - 1 + total) % total
    }
}

/// Número digitado no campo de página (1 a N) convertido para índice (0 a N-1).
public enum CampoPagina {
    public static func indice(de texto: String, total: Int) -> Int? {
        guard total > 0, let n = Int(texto.trimmingCharacters(in: .whitespaces)) else { return nil }
        return min(max(n, 1), total) - 1
    }
}

/// Degraus de zoom usados pelos botões − e + e pelos atalhos ⌘+ e ⌘−.
public enum DegrausZoom {
    public static let valores: [Double] = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 2, 3, 4]

    public static func ajustado(_ atual: Double, aumentar: Bool) -> Double {
        let limiar = 0.001
        if aumentar {
            return valores.first { $0 > atual + limiar } ?? valores[valores.count - 1]
        }
        return valores.last { $0 < atual - limiar } ?? valores[0]
    }
}
