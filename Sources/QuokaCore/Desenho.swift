import Foundation

/// Ferramenta ativa no modo Desenhar.
public enum FerramentaDesenho: String, CaseIterable, Equatable, Sendable {
    case caneta
    case borracha

    public var nome: String {
        switch self {
        case .caneta: return "Caneta"
        case .borracha: return "Borracha"
        }
    }
}

/// Espessuras de traço do modo Desenhar (~1, 2,5 e 5 pt).
public enum EspessuraDesenho: String, CaseIterable, Equatable, Sendable {
    case fina
    case media
    case grossa

    public var pontos: Double {
        switch self {
        case .fina: return 1.0
        case .media: return 2.5
        case .grossa: return 5.0
        }
    }

    public var nome: String {
        switch self {
        case .fina: return "Fina"
        case .media: return "Média"
        case .grossa: return "Grossa"
        }
    }
}

/// Cinco cores da ferramenta Desenhar; o preto usa a tinta #2F2A26 da paleta V07-002.
public enum CorDesenho: String, CaseIterable, Equatable, Sendable {
    case preto
    case vermelho
    case azul
    case verde
    case roxo

    public var nome: String {
        switch self {
        case .preto: return "Preto"
        case .vermelho: return "Vermelho"
        case .azul: return "Azul"
        case .verde: return "Verde"
        case .roxo: return "Roxo"
        }
    }

    public var hex: String {
        switch self {
        case .preto: return "#2F2A26"
        case .vermelho: return "#C62828"
        case .azul: return "#1565C0"
        case .verde: return "#2E7D32"
        case .roxo: return "#6A1B9A"
        }
    }

    public var rgb: (r: Double, g: Double, b: Double) {
        switch self {
        case .preto: return (0x2F / 255.0, 0x2A / 255.0, 0x26 / 255.0)
        case .vermelho: return (0xC6 / 255.0, 0x28 / 255.0, 0x28 / 255.0)
        case .azul: return (0x15 / 255.0, 0x65 / 255.0, 0xC0 / 255.0)
        case .verde: return (0x2E / 255.0, 0x7D / 255.0, 0x32 / 255.0)
        case .roxo: return (0x6A / 255.0, 0x1B / 255.0, 0x9A / 255.0)
        }
    }
}

/// Estado puro do modo Desenhar.
public struct EstadoDesenho: Equatable, Sendable {
    public var ativo: Bool
    public var ferramenta: FerramentaDesenho
    public var espessura: EspessuraDesenho
    public var cor: CorDesenho

    public init(
        ativo: Bool = false,
        ferramenta: FerramentaDesenho = .caneta,
        espessura: EspessuraDesenho = .media,
        cor: CorDesenho = .preto
    ) {
        self.ativo = ativo
        self.ferramenta = ferramenta
        self.espessura = espessura
        self.cor = cor
    }
}
