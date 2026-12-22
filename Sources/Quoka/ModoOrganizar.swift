import SwiftUI
import PDFKit
import AppKit
import UniformTypeIdentifiers
import QuokaCore

/// Modo Organizar: grade de miniaturas com seleção múltipla e arrastar para reordenar.
struct ModoOrganizar: View {
    @EnvironmentObject var modelo: DocumentModel
    private let colunas = [GridItem(.adaptive(minimum: 132), spacing: 14)]

    var body: some View {
        VStack(spacing: 0) {
            barra
            Divider()
            ScrollView {
                LazyVGrid(columns: colunas, spacing: 14) {
                    ForEach(0..<modelo.totalPaginas, id: \.self) { i in
                        CelulaPagina(indice: i)
                    }
                }
                .padding(14)
            }
        }
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    private var barra: some View {
        HStack(spacing: 10) {
            Text(modelo.selecao.vazia ? "Nenhuma página selecionada" : "\(modelo.selecao.indices.count) selecionada(s)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Button { modelo.girarSelecionadas(-90) } label: { Image(systemName: "rotate.left") }
                .help("Girar à esquerda")
            Button { modelo.girarSelecionadas(90) } label: { Image(systemName: "rotate.right") }
                .help("Girar à direita")
            Button { modelo.duplicarSelecionadas() } label: { Image(systemName: "plus.square.on.square") }
                .help("Duplicar")
            Button { modelo.apagarSelecionadas() } label: { Image(systemName: "trash") }
                .help("Apagar")
            Divider().frame(height: 18)
            Button("Concluir") { modelo.organizando = false }
                .keyboardShortcut(.defaultAction)
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }
}

private struct CelulaPagina: View {
    @EnvironmentObject var modelo: DocumentModel
    let indice: Int

    var body: some View {
        let selecionada = modelo.selecao.indices.contains(indice)
        VStack(spacing: 4) {
            Image(nsImage: modelo.miniatura(indice) ?? NSImage())
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 120, height: 160)
                .padding(4)
                .background(selecionada ? Color.accentColor.opacity(0.18) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(selecionada ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: selecionada ? 2 : 1)
                )
            Text("\(indice + 1)")
                .font(.caption)
                .foregroundStyle(selecionada ? Color.accentColor : Color.secondary)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            let modificadores = NSEvent.modifierFlags
            modelo.selecao.clicar(indice,
                                  comando: modificadores.contains(.command),
                                  deslocamento: modificadores.contains(.shift))
        }
        .onDrag { NSItemProvider(object: "\(indice)" as NSString) }
        .onDrop(of: [.plainText], isTargeted: nil) { provedores in
            guard let provedor = provedores.first else { return false }
            _ = provedor.loadObject(ofClass: NSString.self) { objeto, _ in
                guard let texto = objeto as? NSString, let origem = Int(texto as String) else { return }
                DispatchQueue.main.async { modelo.arrastar(origem: origem, para: indice) }
            }
            return true
        }
        .accessibilityLabel("Página \(indice + 1)")
        .accessibilityAddTraits(selecionada ? .isSelected : [])
    }
}

/// Janela para escolher e ordenar os PDFs que serão juntados.
struct JuntarPDFsView: View {
    @EnvironmentObject var modelo: DocumentModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Juntar PDFs").font(.headline)
            Text("A ordem da lista é a ordem no PDF final.")
                .foregroundStyle(.secondary)
            if modelo.listaJuntar.isEmpty {
                Text("Nenhum arquivo ainda. Use \"Adicionar arquivos…\".")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(Array(modelo.listaJuntar.enumerated()), id: \.offset) { i, arquivo in
                        HStack {
                            Text(arquivo.lastPathComponent).lineLimit(1)
                            Spacer()
                            Button { mover(i, -1) } label: { Image(systemName: "chevron.up") }
                                .disabled(i == 0)
                                .help("Subir")
                            Button { mover(i, 1) } label: { Image(systemName: "chevron.down") }
                                .disabled(i == modelo.listaJuntar.count - 1)
                                .help("Descer")
                            Button { modelo.listaJuntar.remove(at: i) } label: { Image(systemName: "xmark") }
                                .help("Tirar da lista")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            HStack {
                Button("Adicionar arquivos…") { modelo.escolherArquivosParaJuntar() }
                Spacer()
                Button("Cancelar") {
                    modelo.juntando = false
                    modelo.listaJuntar = []
                }
                Button("Juntar…") { modelo.juntarArquivos() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(modelo.listaJuntar.count < 2)
            }
        }
        .padding(16)
        .frame(width: 480, height: 360)
    }

    private func mover(_ i: Int, _ delta: Int) {
        let destino = i + delta
        guard modelo.listaJuntar.indices.contains(destino) else { return }
        modelo.listaJuntar.swapAt(i, destino)
    }
}
