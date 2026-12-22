import AppKit
import SwiftUI

// Gera Resources/Quoka.icns a partir de um desenho vetorial do quokka, no estilo dos ícones do
// Capy e do Boto: traço preto contínuo, perfil voltado à esquerda, olho fechado, fundo branco.
// Grade de ícone do macOS: tela de 1024 pt, corpo de 824 pt com cantos contínuos, sombra suave.
//
//   swift scripts/gerar-icone.swift [saida-de-previa.png]      (na raiz do repositório)

let raiz = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("Quoka.iconset", isDirectory: true)
let saida = raiz.appendingPathComponent("Resources/Quoka.icns")

/// Desenho em coordenadas de 1024 pt com origem no canto superior esquerdo.
func desenharQuokka(_ c: CGContext, traco: CGFloat) {
    c.setStrokeColor(CGColor(gray: 0, alpha: 1))
    c.setFillColor(CGColor(gray: 0, alpha: 1))
    c.setLineWidth(traco)
    c.setLineCap(.round)
    c.setLineJoin(.round)

    // Contorno: nuca saindo pela direita, alto da cabeça, testa, focinho curto e queixo até o pescoço.
    let cabeca = CGMutablePath()
    cabeca.move(to: CGPoint(x: 960, y: 640))
    cabeca.addCurve(to: CGPoint(x: 540, y: 300), control1: CGPoint(x: 910, y: 400), control2: CGPoint(x: 740, y: 280))
    cabeca.addCurve(to: CGPoint(x: 290, y: 455), control1: CGPoint(x: 420, y: 315), control2: CGPoint(x: 335, y: 385))
    cabeca.addCurve(to: CGPoint(x: 210, y: 545), control1: CGPoint(x: 255, y: 495), control2: CGPoint(x: 220, y: 515))
    // O queixo nasce no canto da boca, como no Capy.
    cabeca.move(to: CGPoint(x: 262, y: 620))
    cabeca.addCurve(to: CGPoint(x: 420, y: 720), control1: CGPoint(x: 300, y: 670), control2: CGPoint(x: 380, y: 680))
    cabeca.addCurve(to: CGPoint(x: 470, y: 960), control1: CGPoint(x: 450, y: 760), control2: CGPoint(x: 460, y: 860))
    c.addPath(cabeca)
    c.strokePath()

    // Orelha pequena e redonda, atrás do alto da cabeça.
    let orelha = CGMutablePath()
    orelha.move(to: CGPoint(x: 590, y: 305))
    orelha.addCurve(to: CGPoint(x: 690, y: 185), control1: CGPoint(x: 580, y: 230), control2: CGPoint(x: 630, y: 180))
    orelha.addCurve(to: CGPoint(x: 770, y: 345), control1: CGPoint(x: 770, y: 190), control2: CGPoint(x: 800, y: 280))
    c.addPath(orelha)
    c.strokePath()

    // Nariz.
    c.fillEllipse(in: CGRect(x: 178, y: 538, width: 62, height: 50))

    // Sorriso do quokka: curva para cima no fim.
    let sorriso = CGMutablePath()
    sorriso.move(to: CGPoint(x: 262, y: 620))
    sorriso.addCurve(to: CGPoint(x: 390, y: 575), control1: CGPoint(x: 310, y: 650), control2: CGPoint(x: 370, y: 630))
    c.addPath(sorriso)
    c.strokePath()

    // Olho fechado.
    let olho = CGMutablePath()
    olho.move(to: CGPoint(x: 420, y: 455))
    olho.addCurve(to: CGPoint(x: 510, y: 455), control1: CGPoint(x: 440, y: 492), control2: CGPoint(x: 490, y: 492))
    c.addPath(olho)
    c.strokePath()
}

func renderizar(tamanho: Int) -> CGImage {
    let escala = CGFloat(tamanho) / 1024
    let c = CGContext(data: nil, width: tamanho, height: tamanho, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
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
    c.translateBy(x: 0, y: CGFloat(tamanho))
    c.scaleBy(x: escala, y: -escala)
    // Traço mais grosso nos tamanhos pequenos, para não ficar cinza.
    desenharQuokka(c, traco: tamanho <= 32 ? 60 : tamanho <= 64 ? 46 : 34)
    c.restoreGState()

    c.addPath(forma)
    c.setStrokeColor(CGColor(gray: 0, alpha: 0.08))
    c.setLineWidth(max(1, 2 * escala))
    c.strokePath()
    return c.makeImage()!
}

func gravarPNG(_ imagem: CGImage, em url: URL) throws {
    try NSBitmapImageRep(cgImage: imagem).representation(using: .png, properties: [:])!.write(to: url, options: .atomic)
}

if CommandLine.arguments.count > 1 {
    try gravarPNG(renderizar(tamanho: Int(CommandLine.arguments.dropFirst(2).first ?? "512")!), em: URL(fileURLWithPath: CommandLine.arguments[1]))
    exit(0)
}

let tamanhos: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32), ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256), ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512), ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for (nome, tamanho) in tamanhos {
    try gravarPNG(renderizar(tamanho: tamanho), em: iconset.appendingPathComponent(nome))
}
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", saida.path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { fatalError("iconutil falhou") }
print("Gravado \(saida.path)")
