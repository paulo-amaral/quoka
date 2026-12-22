import SwiftUI
import PDFKit
import AppKit
import UniformTypeIdentifiers
import QuokaCore

/// Folha Marcar: números, cabeçalho e rodapé, marca d'água e carimbo. A prévia mostra a página atual já com as marcas.
struct MarcarView: View {
    @EnvironmentObject var modelo: DocumentModel
    @State private var o = OpcoesMarcas()
    @State private var previa: NSImage?
    @State private var nomeImagem = ""

    private var intervaloValido: Bool {
        (try? Marcas.paginas(o.paginas, total: modelo.totalPaginas)) != nil
    }

    private var podeAplicar: Bool {
        intervaloValido && (o.temMarcaNaPagina || o.carimbo)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            Form {
                Section("Números de página") {
                    Toggle("Numerar páginas", isOn: $o.numerar)
                    if o.numerar {
                        Picker("Posição", selection: $o.posicaoNumero) {
                            ForEach(PosicaoMarca.allCases, id: \.self) { Text($0.rotulo).tag($0) }
                        }
                        Picker("Formato", selection: $o.formatoNumero) {
                            ForEach(FormatoNumero.allCases, id: \.self) { Text($0.rotulo).tag($0) }
                        }
                        Stepper("Começar em \(o.numeroInicial)", value: $o.numeroInicial, in: 0...9999)
                        HStack {
                            Text("Tamanho \(Int(o.tamanhoNumero)) pt")
                            Slider(value: $o.tamanhoNumero, in: 6...24)
                        }
                    }
                }

                Section("Cabeçalho e rodapé") {
                    TextField("Cabeçalho", text: $o.cabecalho)
                    TextField("Rodapé", text: $o.rodape)
                    Text("Use {pagina}, {total}, {data} ou {arquivo}.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Marca d'água") {
                    Toggle("Aplicar marca d'água", isOn: $o.marcaDagua)
                    if o.marcaDagua {
                        Picker("Tipo", selection: $o.usarImagem) {
                            Text("Texto").tag(false)
                            Text("Imagem").tag(true)
                        }
                        .pickerStyle(.segmented)
                        if o.usarImagem {
                            HStack {
                                Button("Escolher imagem…") { escolherImagem() }
                                Text(nomeImagem.isEmpty ? "PNG ou JPG" : nomeImagem)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        } else {
                            TextField("Texto da marca", text: $o.textoMarca)
                        }
                        HStack {
                            Text("Opacidade \(Int(o.opacidade * 100))%")
                            Slider(value: $o.opacidade, in: 0.05...1)
                        }
                        HStack {
                            Text("Ângulo \(Int(o.graus))°")
                            Slider(value: $o.graus, in: -90...90)
                        }
                        HStack {
                            Text("Tamanho \(Int(o.tamanhoMarca))")
                            Slider(value: $o.tamanhoMarca, in: 60...600)
                        }
                        Toggle("Repetir em mosaico", isOn: $o.mosaico)
                    }
                }

                Section("Carimbo") {
                    Toggle("Carimbar a página atual", isOn: $o.carimbo)
                    if o.carimbo {
                        Picker("Modelo", selection: $o.carimboPronto) {
                            ForEach(CarimboPronto.allCases, id: \.self) { Text($0.rotulo).tag($0) }
                        }
                        TextField("Texto livre (opcional)", text: $o.carimboLivre)
                        Text("O carimbo fica no canto superior direito e pode ser movido ou apagado como outra anotação.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Páginas") {
                    TextField("Ex.: 1-3, 5 (vazio = todas)", text: $o.paginas)
                    if !intervaloValido {
                        Text("Não entendi as páginas. Use números como 1-3, 5.")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .formStyle(.grouped)
            .frame(width: 340)

            VStack(spacing: 12) {
                Text("Prévia da página \(modelo.indicePagina + 1)")
                    .font(.headline)
                ZStack {
                    Rectangle()
                        .fill(Color(nsColor: .controlBackgroundColor))
                    if let previa {
                        Image(nsImage: previa)
                            .resizable()
                            .scaledToFit()
                            .padding(8)
                            .accessibilityLabel("Prévia das marcas")
                    } else {
                        Text("Sem prévia")
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 360, height: 470)
                .overlay(Rectangle().stroke(Color(nsColor: .separatorColor)))

                Text("Aplicadas de uma vez. ⌘Z desfaz.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack {
                    Button("Cancelar") { modelo.marcando = false }
                        .keyboardShortcut(.cancelAction)
                    Button("Aplicar") {
                        if modelo.aplicarMarcas(o) { modelo.marcando = false }
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!podeAplicar)
                }
            }
        }
        .padding(20)
        .frame(height: 600)
        .onAppear { atualizarPrevia() }
        .onChange(of: o) { _ in atualizarPrevia() }
    }

    private func atualizarPrevia() {
        previa = modelo.previaMarcas(o)
    }

    /// Escolhe um PNG ou JPG para a marca d'água.
    private func escolherImagem() {
        let painel = NSOpenPanel()
        painel.allowedContentTypes = [.png, .jpeg]
        painel.allowsMultipleSelection = false
        guard painel.runModal() == .OK, let url = painel.url,
              let imagem = NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return
        }
        o.imagem = imagem
        nomeImagem = url.lastPathComponent
    }
}

/// Folha Arquivo > Propriedades: título, autor, assunto e palavras-chave do PDF.
struct PropriedadesView: View {
    @EnvironmentObject var modelo: DocumentModel
    @State private var titulo = ""
    @State private var autor = ""
    @State private var assunto = ""
    @State private var palavras = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Propriedades do PDF")
                .font(.headline)
            Form {
                TextField("Título", text: $titulo)
                TextField("Autor", text: $autor)
                TextField("Assunto", text: $assunto)
                TextField("Palavras-chave", text: $palavras)
                Text("Separe as palavras-chave por vírgula.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Cancelar") { modelo.propriedades = false }
                    .keyboardShortcut(.cancelAction)
                Button("Aplicar") {
                    if modelo.aplicarPropriedades(titulo: titulo, autor: autor, assunto: assunto, palavrasChave: palavras) {
                        modelo.propriedades = false
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
        .onAppear(perform: carregar)
    }

    private func carregar() {
        let atributos = modelo.document?.documentAttributes ?? [:]
        titulo = atributos[PDFDocumentAttribute.titleAttribute] as? String ?? ""
        autor = atributos[PDFDocumentAttribute.authorAttribute] as? String ?? ""
        assunto = atributos[PDFDocumentAttribute.subjectAttribute] as? String ?? ""
        if let lista = atributos[PDFDocumentAttribute.keywordsAttribute] as? [String] {
            palavras = lista.joined(separator: ", ")
        } else {
            palavras = atributos[PDFDocumentAttribute.keywordsAttribute] as? String ?? ""
        }
    }
}
