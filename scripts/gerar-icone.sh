#!/bin/zsh
# Monta Resources/Quoka.icns a partir dos PNGs prontos em assets/ (quokka_pdf_icon_<lado>x<lado>.png).
# Os PNGs vêm com fundo branco opaco em volta do cartão; no Dock isso vira um quadrado branco.
# O script recorta o cartão na grade da Apple (corpo de 824 em 1024, cantos contínuos de 185,4),
# deixa transparente o que fica fora e põe a sombra e o contorno fino dos ícones do macOS.
# Uso, na raiz do repositório: scripts/gerar-icone.sh [previa.png]
set -euo pipefail

raiz=${0:A:h:h}
pasta=$(mktemp -d)/Quoka.iconset
mkdir -p "$pasta"

swift - "$raiz/assets/quokka_pdf_icon" "$pasta" "${1:-}" <<'EOF'
import AppKit
import SwiftUI

let origem = CommandLine.arguments[1], pasta = CommandLine.arguments[2], previa = CommandLine.arguments[3]

func recortar(lado: Int) -> CGImage {
    let arquivo = "\(origem)_\(lado)x\(lado).png"
    guard let imagem = NSImage(contentsOfFile: arquivo)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        fatalError("Falta \(arquivo)")
    }
    let escala = CGFloat(lado) / 1024
    let c = CGContext(data: nil, width: lado, height: lado, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.interpolationQuality = .high
    let corpo = CGRect(x: 100 * escala, y: 100 * escala, width: 824 * escala, height: 824 * escala)
    let forma = RoundedRectangle(cornerRadius: 185.4 * escala, style: .continuous).path(in: corpo).cgPath

    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -10 * escala), blur: 20 * escala, color: CGColor(gray: 0, alpha: 0.28))
    c.addPath(forma)
    c.setFillColor(CGColor(gray: 1, alpha: 1))
    c.fillPath()
    c.restoreGState()

    c.saveGState()
    c.addPath(forma)
    c.clip()
    c.draw(imagem, in: CGRect(x: 0, y: 0, width: lado, height: lado))
    c.restoreGState()

    c.addPath(forma)
    c.setStrokeColor(CGColor(gray: 0, alpha: 0.08))
    c.setLineWidth(max(1, 2 * escala))
    c.strokePath()
    return c.makeImage()!
}

func gravar(_ imagem: CGImage, _ caminho: String) {
    try! NSBitmapImageRep(cgImage: imagem).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: caminho), options: .atomic)
}

if !previa.isEmpty {
    gravar(recortar(lado: 1024), previa)
    exit(0)
}
let tamanhos = [("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
                ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256),
                ("icon_256x256@2x", 512), ("icon_512x512", 512), ("icon_512x512@2x", 1024)]
for (nome, lado) in tamanhos { gravar(recortar(lado: lado), "\(pasta)/\(nome).png") }
EOF

[[ -n "${1:-}" ]] && { echo "Prévia gravada em $1"; exit 0; }
iconutil -c icns "$pasta" -o "$raiz/Resources/Quoka.icns"
echo "Resources/Quoka.icns gerado a partir de assets/"
