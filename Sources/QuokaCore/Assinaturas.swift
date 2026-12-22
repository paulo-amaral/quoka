import Foundation

/// Uma assinatura salva. A imagem fica no disco da app (Application Support), não aqui.
public struct Assinatura: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    /// Nome do arquivo da imagem dentro da pasta de assinaturas, por exemplo "<uuid>.png".
    public let arquivo: String

    public init(id: UUID = UUID(), arquivo: String) {
        self.id = id
        self.arquivo = arquivo
    }
}

/// Lista ordenada de assinaturas, com limite de 3 itens.
public struct ListaAssinaturas: Codable, Equatable, Sendable {
    public enum Erro: Error, Equatable {
        case limiteAtingido
        case naoEncontrada

        public var mensagem: String {
            switch self {
            case .limiteAtingido: return "Você já tem 3 assinaturas. Apague uma para salvar outra."
            case .naoEncontrada: return "Assinatura não encontrada."
            }
        }
    }

    public static let limite = 3

    public private(set) var itens: [Assinatura]

    public init(itens: [Assinatura] = []) {
        self.itens = Array(itens.prefix(Self.limite))
    }

    public var quantidade: Int { itens.count }
    public var cheia: Bool { itens.count >= Self.limite }

    /// Adiciona no fim da lista. Recusa quando já há 3.
    @discardableResult
    public mutating func adicionar(_ assinatura: Assinatura) throws -> Assinatura {
        guard !cheia else { throw Erro.limiteAtingido }
        itens.append(assinatura)
        return assinatura
    }

    /// Remove pelo id e devolve o item removido, para o chamador apagar a imagem.
    @discardableResult
    public mutating func remover(id: UUID) throws -> Assinatura {
        guard let indice = itens.firstIndex(where: { $0.id == id }) else { throw Erro.naoEncontrada }
        return itens.remove(at: indice)
    }

    /// Move um item para outra posição, mantendo a ordem dos demais.
    public mutating func mover(id: UUID, para destino: Int) throws {
        guard let origem = itens.firstIndex(where: { $0.id == id }) else { throw Erro.naoEncontrada }
        let item = itens.remove(at: origem)
        let posicao = min(max(destino, 0), itens.count)
        itens.insert(item, at: posicao)
    }
}
