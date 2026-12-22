import SwiftUI
import AppKit
import QuokaCore

/// Folha para desenhar ou importar uma assinatura, e escolher uma das salvas (até 3).
struct AssinaturaView: View {
    @EnvironmentObject var modelo: DocumentModel
    @ObservedObject var armazem: ArmazemAssinaturas
    @State private var tracos: [[CGPoint]] = []
    @State private var atual: [CGPoint] = []
    @State private var erro: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Assinatura").font(.headline)
            Text("Desenhe com o mouse ou o trackpad, ou importe um PNG ou JPG.")
                .foregroundStyle(.secondary)

            GeometryReader { area in
                ZStack {
                    RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .textBackgroundColor))
                    RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.4))
                    Path { caminho in
                        for traco in tracos + [atual] {
                            guard let primeiro = traco.first else { continue }
                            caminho.move(to: primeiro)
                            for ponto in traco.dropFirst() { caminho.addLine(to: ponto) }
                        }
                    }
                    .stroke(Color.primary, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                }
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
                .gesture(
                    // O arrasto continua fora da área: o ponto fica preso à borda, senão o traço cobre a folha.
                    DragGesture(minimumDistance: 0)
                        .onChanged { valor in
                            atual.append(CGPoint(x: min(max(valor.location.x, 0), area.size.width),
                                                 y: min(max(valor.location.y, 0), area.size.height)))
                        }
                        .onEnded { _ in
                            if atual.count > 1 { tracos.append(atual) }
                            atual = []
                        }
                )
            }
            .frame(height: 160)

            HStack {
                Button("Limpar desenho") { tracos = []; atual = [] }
                    .disabled(tracos.isEmpty)
                Button("Importar imagem…") { importar() }
                Spacer()
                Button("Salvar assinatura") { salvarDesenho() }
                    .disabled(tracos.isEmpty || armazem.lista.cheia)
            }

            if let erro {
                Text(erro).foregroundStyle(.red)
            }

            Divider()
            Text("Assinaturas salvas (\(armazem.lista.quantidade) de \(ListaAssinaturas.limite))")
                .font(.subheadline)
            if armazem.lista.itens.isEmpty {
                Text("Nenhuma assinatura salva ainda.").foregroundStyle(.secondary)
            }
            ForEach(armazem.lista.itens) { assinatura in
                HStack {
                    if let imagem = armazem.imagem(assinatura) {
                        Image(nsImage: imagem)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 120, height: 40)
                            .background(Color.secondary.opacity(0.08))
                    }
                    Spacer()
                    Button("Colocar na página") { colocar(assinatura) }
                    Button(role: .destructive) { apagar(assinatura) } label: {
                        Image(systemName: "trash")
                    }
                    .help("Apagar assinatura")
                }
            }

            HStack {
                Spacer()
                Button("Fechar") { modelo.assinando = false }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 520)
    }

    private func salvarDesenho() {
        guard let png = DesenhoAssinatura.png(tracos: tracos) else {
            erro = "Não consegui criar a imagem da assinatura. Desenhe de novo."
            return
        }
        do {
            _ = try armazem.salvar(png: png)
            tracos = []
            erro = nil
        } catch let e as ListaAssinaturas.Erro {
            erro = e.mensagem
        } catch {
            erro = "Não consegui salvar a assinatura."
        }
    }

    private func importar() {
        let painel = NSOpenPanel()
        painel.allowedContentTypes = [.png, .jpeg]
        painel.allowsMultipleSelection = false
        guard painel.runModal() == .OK, let arquivo = painel.url else { return }
        guard let png = DesenhoAssinatura.pngDeArquivo(arquivo) else {
            erro = "Não consegui abrir essa imagem."
            return
        }
        do {
            _ = try armazem.salvar(png: png)
            erro = nil
        } catch let e as ListaAssinaturas.Erro {
            erro = e.mensagem
        } catch {
            erro = "Não consegui salvar a assinatura."
        }
    }

    private func colocar(_ assinatura: Assinatura) {
        guard let imagem = armazem.imagem(assinatura) else {
            erro = "A imagem desta assinatura não está mais no computador."
            return
        }
        modelo.assinando = false
        DispatchQueue.main.async { modelo.iniciarColocacao(imagem: imagem, assinatura: assinatura) }
    }

    private func apagar(_ assinatura: Assinatura) {
        do {
            try armazem.apagar(assinatura)
        } catch {
            erro = "Não consegui apagar esta assinatura."
        }
    }
}
