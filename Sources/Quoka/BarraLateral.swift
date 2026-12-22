import SwiftUI
import PDFKit

/// Barra lateral com as abas Páginas (miniaturas) e Sumário (índice do PDF).
struct BarraLateral: View {
    @EnvironmentObject var modelo: DocumentModel

    var body: some View {
        VStack(spacing: 8) {
            Picker("Conteúdo", selection: $modelo.abaLateral) {
                ForEach(DocumentModel.AbaLateral.allCases, id: \.self) { aba in
                    Text(aba.rawValue).tag(aba)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 8)
            .padding(.top, 8)

            switch modelo.abaLateral {
            case .paginas: listaPaginas
            case .sumario: listaSumario
            case .notas: listaNotas
            }
        }
        .frame(width: 220)
        .background(.regularMaterial)
    }

    private var listaPaginas: some View {
        ScrollViewReader { leitor in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(0..<modelo.totalPaginas, id: \.self) { i in
                        Button { modelo.ir(paraPagina: i) } label: {
                            Miniatura(imagem: modelo.miniatura(i), numero: i + 1, atual: i == modelo.indicePagina)
                        }
                        .buttonStyle(.plain)
                        .id(i)
                    }
                }
                .padding(8)
            }
            .onChange(of: modelo.indicePagina) { nova in
                leitor.scrollTo(nova, anchor: .center)
            }
        }
    }

    @ViewBuilder
    private var listaNotas: some View {
        if modelo.anotacoes.todas.isEmpty {
            Text("Nenhuma anotação ainda. Selecione um texto e use o menu Anotar.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(modelo.anotacoes.ordenadas) { anotacao in
                        HStack(alignment: .top, spacing: 6) {
                            Button { modelo.ir(paraAnotacao: anotacao) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Página \(anotacao.pagina + 1) · \(anotacao.tipo.rotulo)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(anotacao.texto.isEmpty ? anotacao.tipo.rotulo : anotacao.texto)
                                        .lineLimit(3)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Button { modelo.removerAnotacao(anotacao.id) } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .help("Apagar anotação")
                            .accessibilityLabel("Apagar anotação")
                        }
                        .padding(.horizontal, 8)
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }

    @ViewBuilder
    private var listaSumario: some View {
        if modelo.sumario.isEmpty {
            Text("Este PDF não tem sumário.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(modelo.sumario) { item in
                        Button { modelo.ir(para: item.destino) } label: {
                            Text(item.titulo)
                                .lineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .disabled(item.destino == nil)
                        .padding(.leading, CGFloat(item.nivel) * 12 + 8)
                        .padding(.trailing, 8)
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }
}

private struct Miniatura: View {
    let imagem: NSImage?
    let numero: Int
    let atual: Bool

    var body: some View {
        VStack(spacing: 4) {
            Image(nsImage: imagem ?? NSImage())
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 120, height: 160)
                .overlay(
                    RoundedRectangle(cornerRadius: 2)
                        .stroke(atual ? Color.accentColor : Color.clear, lineWidth: 2)
                )
            Text("\(numero)")
                .font(.caption)
                .foregroundStyle(atual ? Color.accentColor : Color.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Página \(numero)")
        .accessibilityAddTraits(atual ? .isSelected : [])
    }
}
