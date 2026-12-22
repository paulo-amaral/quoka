import Foundation

/// Geometria de colocar uma assinatura numa página, em coordenadas normalizadas (0 a 1 da página).
/// Usa o mesmo Retangulo das anotações, então a posição não depende de escala de zoom.
public enum Posicionamento {
    /// Menor largura permitida, como fração da página, para a assinatura não sumir.
    public static let larguraMinima = 0.05

    /// Retângulo inicial: centralizado, com a largura pedida e a proporção da imagem.
    public static func inicial(largura: Double, proporcaoImagem: Double) -> Retangulo {
        let l = max(larguraMinima, min(largura, 1))
        let a = proporcaoImagem > 0 ? l / proporcaoImagem : l
        return Retangulo(x: (1 - l) / 2, y: (1 - min(a, 1)) / 2, largura: l, altura: min(a, 1))
    }

    /// Arrasta o retângulo por um deslocamento normalizado, sem sair da página.
    public static func arrastar(_ r: Retangulo, dx: Double, dy: Double) -> Retangulo {
        let x = min(max(r.x + dx, 0), 1 - r.largura)
        let y = min(max(r.y + dy, 0), 1 - r.altura)
        return Retangulo(x: x, y: y, largura: r.largura, altura: r.altura)
    }

    /// Redimensiona pelo canto inferior direito, mantendo a proporção da imagem e respeitando a página.
    public static func redimensionar(_ r: Retangulo, novaLargura: Double, proporcaoImagem: Double) -> Retangulo {
        let maxLargura = 1 - r.x
        let maxAltura = 1 - r.y
        var l = min(max(novaLargura, larguraMinima), maxLargura)
        var a = proporcaoImagem > 0 ? l / proporcaoImagem : r.altura
        if a > maxAltura {
            a = maxAltura
            l = proporcaoImagem > 0 ? a * proporcaoImagem : l
        }
        return Retangulo(x: r.x, y: r.y, largura: min(l, maxLargura), altura: min(a, maxAltura))
    }
}
