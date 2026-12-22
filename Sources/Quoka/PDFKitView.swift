import SwiftUI
import PDFKit
import CoreImage

/// Cor da página para ler, como os temas do Livros. A interface do app segue a aparência do sistema.
enum TemaLeitura: String, CaseIterable, Identifiable {
    case original = "Original"
    case sepia = "Sépia"
    case noite = "Noite"

    static let chave = "temaLeitura"
    var id: Self { self }

    var simbolo: String {
        switch self {
        case .original: "doc"
        case .sepia: "cup.and.saucer"
        case .noite: "moon"
        }
    }

    /// Filtros aplicados sobre a vista do PDF; o arquivo não muda.
    var filtros: [CIFilter] {
        switch self {
        case .original:
            return []
        case .sepia:
            // Papel creme: o branco perde um pouco de verde e mais de azul; o preto continua preto.
            let matriz = CIFilter(name: "CIColorMatrix")!
            matriz.setValue(CIVector(x: 1, y: 0, z: 0, w: 0), forKey: "inputRVector")
            matriz.setValue(CIVector(x: 0, y: 0.94, z: 0, w: 0), forKey: "inputGVector")
            matriz.setValue(CIVector(x: 0, y: 0, z: 0.82, w: 0), forKey: "inputBVector")
            return [matriz]
        case .noite:
            // Inverte o brilho e gira o matiz de volta, para os destaques continuarem amarelos, verdes e rosa.
            // Depois aproxima os extremos: fundo cinza bem escuro e texto quase branco cansam menos que preto e branco puros.
            let matiz = CIFilter(name: "CIHueAdjust")!
            matiz.setValue(Double.pi, forKey: kCIInputAngleKey)
            let suave = CIFilter(name: "CIColorMatrix")!
            suave.setValue(CIVector(x: 0.84, y: 0, z: 0, w: 0), forKey: "inputRVector")
            suave.setValue(CIVector(x: 0, y: 0.84, z: 0, w: 0), forKey: "inputGVector")
            suave.setValue(CIVector(x: 0, y: 0, z: 0.84, w: 0), forKey: "inputBVector")
            suave.setValue(CIVector(x: 0.025, y: 0.025, z: 0.03, w: 0), forKey: "inputBiasVector")
            return [CIFilter(name: "CIColorInvert")!, matiz, suave]
        }
    }
}

/// Visualização PDF (PDFKit). Avisa o modelo ao trocar de página ou de zoom.
struct PDFKitView: NSViewRepresentable {
    let modelo: DocumentModel
    let tema: TemaLeitura

    func makeCoordinator() -> Coordenador { Coordenador(modelo: modelo) }

    func makeNSView(context: Context) -> PDFView {
        let view = PDFViewComMenu(modelo: modelo)
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displaysPageBreaks = true
        view.backgroundColor = .underPageBackgroundColor
        view.wantsLayer = true
        view.contentFilters = tema.filtros
        modelo.reconectar(view)
        let centro = NotificationCenter.default
        centro.addObserver(context.coordinator, selector: #selector(Coordenador.paginaMudou),
                           name: .PDFViewPageChanged, object: view)
        centro.addObserver(context.coordinator, selector: #selector(Coordenador.escalaMudou),
                           name: .PDFViewScaleChanged, object: view)
        return view
    }

    func updateNSView(_ view: PDFView, context: Context) {
        view.contentFilters = tema.filtros
    }

    @MainActor
    final class Coordenador: NSObject {
        let modelo: DocumentModel

        init(modelo: DocumentModel) {
            self.modelo = modelo
        }

        @objc func paginaMudou() { modelo.paginaMudou() }
        @objc func escalaMudou() { modelo.escalaMudou() }
    }
}

/// PDFView com item "Perguntar sobre a seleção" no menu de contexto da seleção (A5) e editor próprio para notas.
@MainActor
private final class PDFViewComMenu: PDFView {
    private weak var modelo: DocumentModel?

    init(modelo: DocumentModel) {
        self.modelo = modelo
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Clique numa nota adesiva abre o editor do Quoka. O balão do PDFKit sai do lugar, não se lê no
    /// modo escuro e tem um botão branco sobre o amarelo; por isso nenhum balão dele chega a abrir.
    override func mouseDown(with event: NSEvent) {
        let ponto = convert(event.locationInWindow, from: nil)
        if let pagina = page(for: ponto, nearest: false),
           let anotacao = pagina.annotation(at: convert(ponto, to: pagina)) {
            if anotacao.type == "Text" {
                modelo?.editarNota(anotacao)
                return
            }
            // Balão do PDFKit (destaque ou sublinhado com texto): sai antes de abrir; o texto está na barra lateral.
            if anotacao.type == "Popup" {
                pagina.removeAnnotation(anotacao)
                return
            }
            if let balao = anotacao.popup {
                pagina.removeAnnotation(balao)
                anotacao.popup = nil
            }
        }
        super.mouseDown(with: event)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event) ?? NSMenu()
        guard let selecao = currentSelection?.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !selecao.isEmpty else {
            return menu
        }
        if !menu.items.isEmpty {
            menu.insertItem(.separator(), at: 0)
        }
        let item = NSMenuItem(
            title: "Perguntar sobre a seleção",
            action: #selector(perguntarIA),
            keyEquivalent: ""
        )
        item.target = self
        menu.insertItem(item, at: 0)
        return menu
    }

    @objc private func perguntarIA() {
        modelo?.prepararPerguntaSobreSelecao()
    }
}
