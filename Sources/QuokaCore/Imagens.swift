import Foundation

/// Formato de saída para exportar páginas do PDF como imagens.
public enum FormatoImagem: String, CaseIterable, Equatable, Sendable {
    case png
    case jpeg

    public var extensao: String { rawValue }

    public var rotulo: String {
        switch self {
        case .png: return "PNG"
        case .jpeg: return "JPEG"
        }
    }
}

/// Resoluções suportadas na exportação de PDF para imagens.
public enum ResolucaoDPI: Int, CaseIterable, Equatable, Sendable {
    case dpi72 = 72
    case dpi150 = 150
    case dpi300 = 300

    public var escala: Double { Double(rawValue) / 72.0 }

    public var rotulo: String { "\(rawValue) dpi" }
}

/// Tamanho da página ao criar um PDF a partir de imagens.
public enum TamanhoPaginaDestino: String, CaseIterable, Equatable, Sendable {
    case comoImagem
    case a4
    case carta

    public var rotulo: String {
        switch self {
        case .comoImagem: return "Como a imagem"
        case .a4: return "A4, ajustada"
        case .carta: return "Carta, ajustada"
        }
    }

    /// Dimensões em pontos (72 dpi) quando o tamanho é fixo; nil para "como a imagem".
    public var dimensoesPt: (largura: Double, altura: Double)? {
        switch self {
        case .comoImagem: return nil
        case .a4: return (595, 842)
        case .carta: return (612, 792)
        }
    }
}

/// Níveis de compressão local de imagens do PDF.
public enum NivelCompressao: String, CaseIterable, Equatable, Sendable {
    case baixo
    case medio
    case alto

    public var rotulo: String {
        switch self {
        case .baixo: return "Baixo"
        case .medio: return "Médio"
        case .alto: return "Alto"
        }
    }

    public var descricao: String {
        switch self {
        case .baixo: return "Alta qualidade, redução leve (até 200 dpi)"
        case .medio: return "Equilibrado (até 150 dpi)"
        case .alto: return "Arquivo menor, qualidade reduzida (até 96 dpi)"
        }
    }

    public var qualidadeJPEG: Double {
        switch self {
        case .baixo: return 0.85
        case .medio: return 0.65
        case .alto: return 0.40
        }
    }

    public var dpiMaximo: Int {
        switch self {
        case .baixo: return 200
        case .medio: return 150
        case .alto: return 96
        }
    }
}

/// Ajustes de cor aplicáveis às páginas do PDF.
public enum AjusteCorPagina: String, CaseIterable, Equatable, Sendable {
    case tonsDeCinza
    case inverterCores

    public var rotulo: String {
        switch self {
        case .tonsDeCinza: return "Tons de cinza"
        case .inverterCores: return "Inverter cores"
        }
    }
}

/// Retângulo posicionado dentro de uma página PDF.
public struct QuadroPagina: Equatable, Sendable {
    public let paginaLargura: Double
    public let paginaAltura: Double
    public let x: Double
    public let y: Double
    public let largura: Double
    public let altura: Double
}

/// Cálculos puros de conversão, resolução, compressão e nomes de arquivo para a v0.8.
public enum Imagens {
    /// Páginas selecionadas (0-based). Texto vazio significa todas as páginas do documento.
    public static func paginas(_ texto: String, total: Int) throws -> [Int] {
        guard total > 0 else { return [] }
        let limpo = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        if limpo.isEmpty { return Array(0..<total) }
        return try IntervaloPaginas.paginas(limpo, total: total)
    }

    /// Dimensões em pixels para uma página em pontos na resolução escolhida.
    public static func tamanhoEmPixels(paginaLarguraPt: Double, paginaAlturaPt: Double, dpi: ResolucaoDPI) -> (largura: Int, altura: Int) {
        let l = max(1, Int((max(1, paginaLarguraPt) * dpi.escala).rounded()))
        let a = max(1, Int((max(1, paginaAlturaPt) * dpi.escala).rounded()))
        return (l, a)
    }

    /// Nome do arquivo exportado com zeros à esquerda para ordenar no Finder.
    public static func nomeArquivoExportado(base: String, pagina: Int, totalPaginas: Int, formato: FormatoImagem) -> String {
        let digitos = max(2, String(max(1, totalPaginas)).count)
        let numero = String(format: "%0\(digitos)d", pagina)
        return "\(base)-p\(numero).\(formato.extensao)"
    }

    /// Calcula o tamanho da página e o retângulo proporcional da imagem.
    public static func quadroAjustado(imagemLargura: Double, imagemAltura: Double, destino: TamanhoPaginaDestino) -> QuadroPagina {
        let iw = max(1, imagemLargura)
        let ih = max(1, imagemAltura)
        guard let fixo = destino.dimensoesPt else {
            return QuadroPagina(paginaLargura: iw, paginaAltura: ih, x: 0, y: 0, largura: iw, altura: ih)
        }
        let margem = 24.0
        let utilW = max(1, fixo.largura - margem * 2)
        let utilH = max(1, fixo.altura - margem * 2)
        let fator = min(utilW / iw, utilH / ih)
        let w = iw * fator
        let h = ih * fator
        let x = (fixo.largura - w) / 2.0
        let y = (fixo.altura - h) / 2.0
        return QuadroPagina(paginaLargura: fixo.largura, paginaAltura: fixo.altura, x: x, y: y, largura: w, altura: h)
    }

    /// Porcentagem de redução de tamanho (positiva quando diminuiu).
    public static func reducaoPercentual(antes: Int64, depois: Int64) -> Int {
        guard antes > 0 else { return 0 }
        let diff = Double(antes - depois) / Double(antes) * 100.0
        return Int(diff.rounded())
    }

    /// Formata bytes em KB ou MB para exibição ao usuário.
    public static func formatarTamanho(_ bytes: Int64) -> String {
        let b = max(0, bytes)
        if b < 1024 { return "\(b) B" }
        let kb = Double(b) / 1024.0
        if kb < 1024 { return String(format: "%.0f KB", kb) }
        let mb = kb / 1024.0
        return String(format: "%.1f MB", mb)
    }
}
