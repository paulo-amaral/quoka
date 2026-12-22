import Foundation

/// Operações sobre a sequência de páginas. Genéricas: o app passa as páginas, o Core só move posições.
/// Posições começam em 0. Um valor repetido na lista resultante significa cópia (feita pelo app).
public enum Paginas {
    /// Move as posições escolhidas para a lacuna `destino` (0...total), mantendo a ordem relativa.
    public static func mover<T>(_ itens: [T], posicoes: Set<Int>, para destino: Int) -> [T] {
        let validas = posicoes.filter { itens.indices.contains($0) }
        guard !validas.isEmpty else { return itens }
        let lacuna = min(max(destino, 0), itens.count)
        let movidos = itens.indices.filter { validas.contains($0) }.map { itens[$0] }
        let restantes = itens.indices.filter { !validas.contains($0) }.map { itens[$0] }
        let antes = validas.filter { $0 < lacuna }.count
        let ponto = lacuna - antes
        return Array(restantes[0..<ponto]) + movidos + Array(restantes[ponto...])
    }

    /// Apaga as posições escolhidas. Nunca apaga todas: devolve a lista original nesse caso.
    public static func apagar<T>(_ itens: [T], posicoes: Set<Int>) -> [T] {
        let mantidas = itens.indices.filter { !posicoes.contains($0) }.map { itens[$0] }
        return mantidas.isEmpty ? itens : mantidas
    }

    /// Duplica cada posição escolhida, colocando a cópia logo depois do original.
    public static func duplicar<T>(_ itens: [T], posicoes: Set<Int>) -> [T] {
        var resultado: [T] = []
        for (i, item) in itens.enumerated() {
            resultado.append(item)
            if posicoes.contains(i) { resultado.append(item) }
        }
        return resultado
    }

    /// Insere `novos` na lacuna `na` (0...total).
    public static func inserir<T>(_ itens: [T], novos: [T], na lacuna: Int) -> [T] {
        let ponto = min(max(lacuna, 0), itens.count)
        return Array(itens[0..<ponto]) + novos + Array(itens[ponto...])
    }

    /// Lacuna para inserir antes ou depois de uma seleção.
    public static func lacunaDepois(_ posicoes: Set<Int>) -> Int? {
        posicoes.max().map { $0 + 1 }
    }

    public static func lacunaAntes(_ posicoes: Set<Int>) -> Int? {
        posicoes.min()
    }
}

/// Seleção múltipla com clique, ⌘-clique (acrescenta ou tira uma) e ⇧-clique (intervalo até a âncora).
public struct SelecaoPaginas: Equatable, Sendable {
    public private(set) var indices: Set<Int> = []
    public private(set) var ancora: Int?

    public init() {}

    public var ordenadas: [Int] { indices.sorted() }
    public var vazia: Bool { indices.isEmpty }

    public mutating func clicar(_ indice: Int, comando: Bool = false, deslocamento: Bool = false) {
        if deslocamento, let base = ancora {
            let intervalo = min(base, indice)...max(base, indice)
            indices = Set(intervalo)
        } else if comando {
            if indices.contains(indice) { indices.remove(indice) } else { indices.insert(indice) }
            ancora = indice
        } else {
            indices = [indice]
            ancora = indice
        }
    }

    public mutating func selecionarTudo(total: Int) {
        indices = Set(0..<max(total, 0))
        ancora = total > 0 ? 0 : nil
    }

    public mutating func limpar() {
        indices = []
        ancora = nil
    }

    /// Tira da seleção as posições que deixaram de existir (depois de apagar ou mover).
    public mutating func ajustar(total: Int) {
        indices = indices.filter { $0 < total }
        if let a = ancora, a >= total { ancora = nil }
    }

    /// Define a seleção depois de um movimento: as posições novas em `nova`.
    public mutating func substituir(por novos: Set<Int>) {
        indices = novos
        ancora = novos.min()
    }
}
