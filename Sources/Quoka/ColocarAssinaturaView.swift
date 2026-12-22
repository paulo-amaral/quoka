import SwiftUI
import QuokaCore

/// Caixa sobre a página para posicionar a assinatura: arrastar move, o canto inferior direito redimensiona.
/// Tudo é guardado em coordenadas normalizadas (Retangulo), então o zoom não muda a posição final.
struct ColocarAssinaturaView: View {
    @EnvironmentObject var modelo: DocumentModel
    let colocacao: ColocacaoAssinatura
    @State private var inicioArrasto: Retangulo?
    @State private var inicioAlca: Retangulo?

    var body: some View {
        if let pagina = modelo.telaDaPagina(colocacao.pagina) {
            let r = colocacao.retangulo
            let x = pagina.minX + r.x * pagina.width
            let y = pagina.minY + (1 - r.y - r.altura) * pagina.height
            let largura = r.largura * pagina.width
            let altura = r.altura * pagina.height

            ZStack(alignment: .topLeading) {
                Image(nsImage: colocacao.imagem)
                    .resizable()
                    .frame(width: largura, height: altura)
                    .overlay(Rectangle().stroke(Color.accentColor, lineWidth: 1))
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture()
                            .onChanged { valor in
                                if inicioArrasto == nil { inicioArrasto = r }
                                guard let base = inicioArrasto else { return }
                                let movido = Posicionamento.arrastar(
                                    base,
                                    dx: valor.translation.width / pagina.width,
                                    dy: -valor.translation.height / pagina.height)
                                modelo.atualizarColocacao(movido)
                            }
                            .onEnded { _ in inicioArrasto = nil }
                    )

                Circle()
                    .fill(Color.accentColor)
                    .frame(width: 12, height: 12)
                    .offset(x: largura - 6, y: altura - 6)
                    .gesture(
                        DragGesture()
                            .onChanged { valor in
                                if inicioAlca == nil { inicioAlca = r }
                                guard let base = inicioAlca else { return }
                                let nova = Posicionamento.redimensionar(
                                    base,
                                    novaLargura: base.largura + valor.translation.width / pagina.width,
                                    proporcaoImagem: colocacao.proporcao)
                                modelo.atualizarColocacao(nova)
                            }
                            .onEnded { _ in inicioAlca = nil }
                    )
            }
            .frame(width: largura, height: altura, alignment: .topLeading)
            .offset(x: x, y: y)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            VStack {
                Spacer()
                HStack(spacing: 12) {
                    Button("Cancelar") { modelo.cancelarColocacao() }
                        .keyboardShortcut(.cancelAction)
                    Button("Aplicar assinatura") { modelo.aplicarAssinatura() }
                        .keyboardShortcut(.defaultAction)
                        .buttonStyle(.borderedProminent)
                }
                .padding(10)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                .padding(.bottom, 20)
            }
        }
    }
}
