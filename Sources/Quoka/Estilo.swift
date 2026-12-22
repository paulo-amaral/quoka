import SwiftUI

/// Medidas comuns da interface, para abas, barra de ferramentas, painéis e campos combinarem.
enum Estilo {
    /// Campos, cartões e bolhas.
    static let raio: CGFloat = 8
    /// Botões da barra de ferramentas e abas.
    static let raioPequeno: CGFloat = 6
}

extension View {
    /// Fundo dos controles que flutuam sobre a página. Sólido, e não material: o material translúcido
    /// deixa a página branca aparecer no modo escuro e o texto secundário some.
    func fundoFlutuante<Forma: InsettableShape>(_ forma: Forma) -> some View {
        background(Color(nsColor: .windowBackgroundColor), in: forma)
            .overlay(forma.strokeBorder(Color(nsColor: .separatorColor)))
            .shadow(color: .black.opacity(0.18), radius: 8, y: 2)
    }
}
