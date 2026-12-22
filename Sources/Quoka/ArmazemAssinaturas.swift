import AppKit
import PDFKit
import SwiftUI
import QuokaCore

/// Assinaturas salvas no computador (Application Support/Quoka/Assinaturas). Nunca vão para a nuvem.
@MainActor
final class ArmazemAssinaturas: ObservableObject {
    @Published private(set) var lista: ListaAssinaturas
    private let pasta: URL
    private let arquivoIndice: URL

    init() {
        let suporte = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let pastaQuoka = suporte.appendingPathComponent("Quoka/Assinaturas", isDirectory: true)
        try? FileManager.default.createDirectory(at: pastaQuoka, withIntermediateDirectories: true)
        pasta = pastaQuoka
        arquivoIndice = pastaQuoka.appendingPathComponent("indice.json")
        if let dados = try? Data(contentsOf: arquivoIndice),
           let lida = try? JSONDecoder().decode(ListaAssinaturas.self, from: dados) {
            lista = lida
        } else {
            lista = ListaAssinaturas()
        }
    }

    func imagem(_ assinatura: Assinatura) -> NSImage? {
        NSImage(contentsOf: pasta.appendingPathComponent(assinatura.arquivo))
    }

    /// Grava o PNG e adiciona à lista. Recusa antes de criar o arquivo quando já há 3.
    func salvar(png: Data) throws -> Assinatura {
        guard !lista.cheia else { throw ListaAssinaturas.Erro.limiteAtingido }
        let assinatura = Assinatura(arquivo: "\(UUID().uuidString).png")
        try png.write(to: pasta.appendingPathComponent(assinatura.arquivo), options: .atomic)
        var nova = lista
        try nova.adicionar(assinatura)
        lista = nova
        persistir()
        return assinatura
    }

    func apagar(_ assinatura: Assinatura) throws {
        var nova = lista
        let removida = try nova.remover(id: assinatura.id)
        try? FileManager.default.removeItem(at: pasta.appendingPathComponent(removida.arquivo))
        lista = nova
        persistir()
    }

    private func persistir() {
        guard let dados = try? JSONEncoder().encode(lista) else { return }
        try? dados.write(to: arquivoIndice, options: .atomic)
    }
}

/// Anotação de imagem para a assinatura. Gravada no PDF com aparência própria (testado com PDFKit).
final class ImagemAssinatura: PDFAnnotation {
    private let cgImage: CGImage?

    init(bounds: CGRect, imagem: NSImage) {
        cgImage = imagem.cgImage(forProposedRect: nil, context: nil, hints: nil)
        super.init(bounds: bounds, forType: .stamp, withProperties: nil)
    }

    required init?(coder: NSCoder) {
        cgImage = nil
        super.init(coder: coder)
    }

    override func draw(with box: PDFDisplayBox, in context: CGContext) {
        guard let cgImage else { return }
        context.draw(cgImage, in: bounds)
    }
}

/// Desenho à mão livre convertido em PNG com fundo transparente.
@MainActor
enum DesenhoAssinatura {
    static func png(tracos: [[CGPoint]]) -> Data? {
        let pontos = tracos.flatMap { $0 }
        guard pontos.count >= 2 else { return nil }
        let minX = pontos.map(\.x).min() ?? 0
        let minY = pontos.map(\.y).min() ?? 0
        let maxX = pontos.map(\.x).max() ?? 0
        let maxY = pontos.map(\.y).max() ?? 0
        let margem: CGFloat = 8
        let deslocados = tracos.map { traco in
            traco.map { CGPoint(x: $0.x - minX + margem, y: $0.y - minY + margem) }
        }
        let vista = TracosView(tracos: deslocados)
            .frame(width: max(maxX - minX, 1) + margem * 2, height: max(maxY - minY, 1) + margem * 2)
        let render = ImageRenderer(content: vista)
        render.scale = 2
        guard let cg = render.cgImage else { return nil }
        return NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])
    }

    /// Importa PNG ou JPG e devolve PNG. PNG preserva o fundo transparente; JPG não tem transparência.
    static func pngDeArquivo(_ url: URL) -> Data? {
        guard let imagem = NSImage(contentsOf: url),
              let tiff = imagem.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }
}

private struct TracosView: View {
    let tracos: [[CGPoint]]

    var body: some View {
        Path { caminho in
            for traco in tracos {
                guard let primeiro = traco.first else { continue }
                caminho.move(to: primeiro)
                for ponto in traco.dropFirst() { caminho.addLine(to: ponto) }
            }
        }
        .stroke(Color.black, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
    }
}
