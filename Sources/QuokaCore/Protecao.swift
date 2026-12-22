import Foundation

/// Permissões que o dono do PDF concede a quem abrir sem a senha de dono.
/// Os valores de bit seguem a tabela PDF (mesma de PDFAccessPermissions), mas o tipo não depende de PDFKit.
public struct Permissoes: Equatable, Sendable {
    public var imprimir: Bool
    public var copiarTexto: Bool
    public var editar: Bool

    public init(imprimir: Bool = true, copiarTexto: Bool = true, editar: Bool = false) {
        self.imprimir = imprimir
        self.copiarTexto = copiarTexto
        self.editar = editar
    }

    /// Bits usados pelo PDF: impressão em alta qualidade (bit 1), alterar conteúdo (bit 2),
    /// extrair conteúdo (bit 4), preencher formulário (bit 7), comentar (bit 6).
    public var bits: UInt {
        var valor: UInt = 0
        if imprimir { valor |= 1 << 1 }
        if copiarTexto { valor |= 1 << 4 }
        if editar {
            valor |= 1 << 2   // alterar conteúdo
            valor |= 1 << 3   // montar (páginas)
            valor |= 1 << 6   // comentar
            valor |= 1 << 7   // preencher formulário
        }
        return valor
    }

    /// Permissões lidas de um valor gravado no PDF.
    public init(bits valor: UInt) {
        imprimir = valor & (1 << 1) != 0
        copiarTexto = valor & (1 << 4) != 0
        editar = valor & (1 << 2) != 0
    }

    /// Conjunto restrito e comum: só ler e imprimir, sem copiar nem editar.
    public static let somenteLeitura = Permissoes(imprimir: true, copiarTexto: false, editar: false)
}
