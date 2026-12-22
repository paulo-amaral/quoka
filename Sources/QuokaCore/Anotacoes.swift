import Foundation

/// Tipo de anotação criada pelo leitor.
public enum TipoAnotacao: String, Codable, Equatable, Sendable {
    case destaque
    case sublinhado
    case nota
}

/// Cores disponíveis: amarelo é o padrão.
public enum CorAnotacao: String, Codable, CaseIterable, Equatable, Sendable {
    case amarelo, verde, rosa, azul
}

/// Retângulo em coordenadas normalizadas (0 a 1) da página, para não depender do tamanho em pontos.
public struct Retangulo: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var largura: Double
    public var altura: Double

    public init(x: Double, y: Double, largura: Double, altura: Double) {
        self.x = Self.limitar(x)
        self.y = Self.limitar(y)
        self.largura = Self.limitar(largura)
        self.altura = Self.limitar(altura)
    }

    /// Converte um retângulo em pontos da página para valores normalizados.
    public static func normalizado(x: Double, y: Double, largura: Double, altura: Double,
                                   paginaLargura: Double, paginaAltura: Double) -> Retangulo? {
        guard paginaLargura > 0, paginaAltura > 0 else { return nil }
        return Retangulo(x: x / paginaLargura, y: y / paginaAltura,
                         largura: largura / paginaLargura, altura: altura / paginaAltura)
    }

    private static func limitar(_ valor: Double) -> Double {
        min(max(valor, 0), 1)
    }
}

/// Uma anotação do usuário numa página.
public struct Anotacao: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var tipo: TipoAnotacao
    public var cor: CorAnotacao
    /// Índice da página, começando em 0.
    public var pagina: Int
    /// Texto da nota adesiva; vazio nos destaques e sublinhados.
    public var texto: String
    public var retangulo: Retangulo

    public init(id: UUID = UUID(), tipo: TipoAnotacao, cor: CorAnotacao = .amarelo,
                pagina: Int, texto: String = "", retangulo: Retangulo) {
        self.id = id
        self.tipo = tipo
        self.cor = cor
        self.pagina = max(0, pagina)
        self.texto = texto
        self.retangulo = retangulo
    }
}

/// Efeito de desfazer ou refazer, para a interface espelhar no PDF.
public enum Efeito: Equatable, Sendable {
    case adicionado(Anotacao)
    case removido(Anotacao)
    /// Mesma anotação (mesmo id), com o texto trocado.
    case editado(antes: Anotacao, depois: Anotacao)
}

/// Lista de anotações de um documento, com desfazer/refazer e marca de alterações não salvas.
public struct Anotacoes: Equatable, Sendable {
    private var itens: [Anotacao] = []
    private var desfazer_: [Efeito] = []   // operações que podem ser desfeitas
    private var refazer_: [Efeito] = []   // operações desfeitas que podem voltar
    /// Verdadeiro desde a última vez em que o documento foi salvo.
    public private(set) var naoSalvo = false

    public init() {}

    public var todas: [Anotacao] { itens }

    /// Anotações em ordem de leitura: página, depois de cima para baixo, depois da esquerda para a direita.
    public var ordenadas: [Anotacao] {
        itens.sorted {
            if $0.pagina != $1.pagina { return $0.pagina < $1.pagina }
            if $0.retangulo.y != $1.retangulo.y { return $0.retangulo.y > $1.retangulo.y }
            return $0.retangulo.x < $1.retangulo.x
        }
    }

    public func anotacoes(naPagina pagina: Int) -> [Anotacao] {
        ordenadas.filter { $0.pagina == pagina }
    }

    public var podeDesfazer: Bool { !desfazer_.isEmpty }
    public var podeRefazer: Bool { !refazer_.isEmpty }

    /// Adiciona uma anotação nova. Limpa o histórico de refazer.
    public mutating func adicionar(_ anotacao: Anotacao) {
        itens.append(anotacao)
        registrar(.adicionado(anotacao))
    }

    /// Remove uma anotação pelo id. Devolve a anotação removida, se existia.
    @discardableResult
    public mutating func remover(id: UUID) -> Anotacao? {
        guard let i = itens.firstIndex(where: { $0.id == id }) else { return nil }
        let removida = itens.remove(at: i)
        registrar(.removido(removida))
        return removida
    }

    /// Troca o texto de uma anotação. Devolve o efeito, ou nil se o id não existe ou o texto é o mesmo.
    @discardableResult
    public mutating func editarTexto(id: UUID, texto: String) -> Efeito? {
        guard let i = itens.firstIndex(where: { $0.id == id }), itens[i].texto != texto else { return nil }
        let antes = itens[i]
        itens[i].texto = texto
        let efeito = Efeito.editado(antes: antes, depois: itens[i])
        registrar(efeito)
        return efeito
    }

    /// Carrega anotações que já existiam no arquivo, sem contar como alteração nem entrar no histórico.
    public mutating func carregar(_ existentes: [Anotacao]) {
        itens.append(contentsOf: existentes)
    }

    /// Desfaz a última operação e devolve o efeito aplicado (para espelhar no PDF).
    @discardableResult
    public mutating func desfazer() -> Efeito? {
        guard let op = desfazer_.popLast() else { return nil }
        let inverso = aplicarInverso(op)
        refazer_.append(op)
        naoSalvo = true
        return inverso
    }

    /// Refaz a última operação desfeita e devolve o efeito aplicado.
    @discardableResult
    public mutating func refazer() -> Efeito? {
        guard let op = refazer_.popLast() else { return nil }
        aplicar(op)
        desfazer_.append(op)
        naoSalvo = true
        return op
    }

    /// Chamado após salvar com sucesso.
    public mutating func marcarSalvo() {
        naoSalvo = false
    }

    // MARK: Interno

    private mutating func registrar(_ efeito: Efeito) {
        desfazer_.append(efeito)
        refazer_.removeAll()
        naoSalvo = true
    }

    /// Aplica um efeito gravado no histórico (usado pelo refazer).
    private mutating func aplicar(_ efeito: Efeito) {
        switch efeito {
        case .adicionado(let a): itens.append(a)
        case .removido(let a): itens.removeAll { $0.id == a.id }
        case .editado(_, let depois): substituir(depois)
        }
    }

    private mutating func substituir(_ a: Anotacao) {
        if let i = itens.firstIndex(where: { $0.id == a.id }) { itens[i] = a }
    }

    /// Desfaz um efeito: devolve o efeito contrário, que a interface precisa espelhar.
    private mutating func aplicarInverso(_ efeito: Efeito) -> Efeito {
        switch efeito {
        case .adicionado(let a):
            itens.removeAll { $0.id == a.id }
            return .removido(a)
        case .removido(let a):
            itens.append(a)
            return .adicionado(a)
        case .editado(let antes, let depois):
            substituir(antes)
            return .editado(antes: depois, depois: antes)
        }
    }
}
