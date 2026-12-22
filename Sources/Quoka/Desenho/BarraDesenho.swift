import SwiftUI
import AppKit
import QuokaCore

/// Barra flutuante escura no topo da página no modo "Desenhar".
struct BarraDesenho: View {
    @EnvironmentObject var modelo: DocumentModel

    var body: some View {
        HStack(spacing: 10) {
            Picker("Ferramenta", selection: $modelo.desenho.ferramenta) {
                Label("Caneta", systemImage: "pencil.tip").tag(FerramentaDesenho.caneta)
                Label("Borracha", systemImage: "eraser").tag(FerramentaDesenho.borracha)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 150)

            Divider().frame(height: 18).overlay(Color.white.opacity(0.25))

            Menu {
                ForEach(EspessuraDesenho.allCases, id: \.self) { esp in
                    Button(esp == modelo.desenho.espessura ? "✓ \(esp.nome)" : esp.nome) {
                        modelo.desenho.espessura = esp
                    }
                }
            } label: {
                Text(modelo.desenho.espessura.nome)
                    .font(.callout)
                    .foregroundStyle(.white)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .accessibilityLabel("Espessura: \(modelo.desenho.espessura.nome)")

            Divider().frame(height: 18).overlay(Color.white.opacity(0.25))

            HStack(spacing: 6) {
                ForEach(CorDesenho.allCases, id: \.self) { cor in
                    let ativa = modelo.desenho.cor == cor
                    Button {
                        modelo.desenho.cor = cor
                        modelo.desenho.ferramenta = .caneta
                    } label: {
                        Circle()
                            .fill(Color(nsColor: Self.nsColor(cor)))
                            .frame(width: 16, height: 16)
                            .overlay(
                                Circle()
                                    .stroke(Color.white, lineWidth: ativa ? 2 : 0)
                                    .padding(-3)
                            )
                            .frame(width: 24, height: 24)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(cor.nome)
                    .accessibilityAddTraits(ativa ? .isSelected : [])
                }
            }

            Divider().frame(height: 18).overlay(Color.white.opacity(0.25))

            Button { modelo.desfazerDesenho() } label: {
                Image(systemName: "arrow.uturn.backward")
                    .foregroundStyle(modelo.podeDesfazerDesenho ? Color.white : Color.white.opacity(0.4))
                    .frame(minWidth: 24, minHeight: 24)
            }
            .buttonStyle(.borderless)
            .disabled(!modelo.podeDesfazerDesenho)
            .help("Desfazer traço")
            .accessibilityLabel("Desfazer")

            Button("Concluído") { modelo.sairDesenhar() }
                .keyboardShortcut(.escape, modifiers: [])
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(red: 0.14, green: 0.13, blue: 0.12).opacity(0.95), in: Capsule())
        .shadow(radius: 6, y: 3)
        .environment(\.colorScheme, .dark)
    }

    static func nsColor(_ cor: CorDesenho) -> NSColor {
        let c = cor.rgb
        return NSColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: 1.0)
    }
}
