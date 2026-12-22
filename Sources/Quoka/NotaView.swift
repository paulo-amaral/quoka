import SwiftUI

/// Editor de nota adesiva: cria uma nota nova ou muda o texto de uma existente.
struct NotaView: View {
    @EnvironmentObject var modelo: DocumentModel
    @State var edicao: EdicaoNota
    @FocusState private var focado: Bool

    private var nova: Bool { edicao.anotacao == nil }
    private var vazia: Bool { edicao.texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(nova ? "Nova nota" : "Editar nota", systemImage: "note.text")
                .font(.headline)
            TextEditor(text: $edicao.texto)
                .font(.body)
                .focused($focado)
                .scrollContentBackground(.hidden)
                .padding(6)
                .frame(minHeight: 120)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor)))
                .accessibilityLabel("Texto da nota")
            if nova {
                Text("A nota fica no canto superior esquerdo da página atual.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack {
                if let id = edicao.anotacao {
                    Button("Apagar nota", role: .destructive) {
                        modelo.notaEditada = nil
                        modelo.removerAnotacao(id)
                    }
                    .help("Apaga a nota do documento; ⌘Z desfaz")
                }
                Spacer()
                Button("Cancelar", role: .cancel) { modelo.notaEditada = nil }
                    .keyboardShortcut(.cancelAction)
                Button(nova ? "Adicionar" : "Salvar") { modelo.concluirNota(edicao) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(vazia)
            }
        }
        .padding(20)
        .frame(width: 400)
        .onAppear { focado = true }
    }
}
