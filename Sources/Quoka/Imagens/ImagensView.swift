import SwiftUI
import AppKit
import UniformTypeIdentifiers
import QuokaCore

/// Folha: PDF → imagens (PNG ou JPEG, intervalo de páginas e 72/150/300 dpi).
struct ExportarImagensView: View {
    @EnvironmentObject var modelo: DocumentModel
    @State private var formato: FormatoImagem = .png
    @State private var dpi: ResolucaoDPI = .dpi150
    @State private var paginas = ""
    @State private var erro: String?

    private var intervaloValido: Bool {
        (try? Imagens.paginas(paginas, total: modelo.totalPaginas)) != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Exportar como imagens")
                .font(.headline)
            Form {
                Picker("Formato", selection: $formato) {
                    ForEach(FormatoImagem.allCases, id: \.self) { Text($0.rotulo).tag($0) }
                }
                .pickerStyle(.segmented)
                Picker("Resolução", selection: $dpi) {
                    ForEach(ResolucaoDPI.allCases, id: \.self) { Text($0.rotulo).tag($0) }
                }
                TextField("Páginas (ex.: 1-3, 5; vazio = todas)", text: $paginas)
            }
            .formStyle(.grouped)

            if let erro {
                Text(erro).font(.caption).foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Cancelar", role: .cancel) { modelo.exportandoImagens = false }
                    .keyboardShortcut(.cancelAction)
                Button("Escolher pasta e exportar…") { exportar() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!intervaloValido)
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    private func exportar() {
        erro = nil
        let painel = NSOpenPanel()
        painel.title = "Escolher pasta para exportar as imagens"
        painel.prompt = "Exportar"
        painel.canChooseDirectories = true
        painel.canChooseFiles = false
        painel.canCreateDirectories = true
        guard painel.runModal() == .OK, let pasta = painel.url else { return }

        do {
            let n = try modelo.exportarPaginasComoImagens(
                paginasTexto: paginas,
                formato: formato,
                dpi: dpi,
                pasta: pasta
            )
            modelo.exportandoImagens = false
            modelo.avisoTitulo = "Exportar imagens"
            modelo.aviso = "\(n) \(n == 1 ? "imagem salva" : "imagens salvas") em \"\(pasta.lastPathComponent)\"."
        } catch let e as ErroIntervalo {
            erro = e.mensagem
        } catch {
            erro = "Não consegui exportar: \(error.localizedDescription)"
        }
    }
}

/// Folha: Imagens → PDF (ordem configurável e tamanho de página).
struct ImagensParaPDFView: View {
    @EnvironmentObject var modelo: DocumentModel
    @State private var arquivos: [URL] = []
    @State private var destino: TamanhoPaginaDestino = .a4
    @State private var erro: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Criar PDF a partir de imagens")
                .font(.headline)

            HStack {
                Button("Adicionar imagens…") { escolherImagens() }
                Spacer()
                Picker("Tamanho da página", selection: $destino) {
                    ForEach(TamanhoPaginaDestino.allCases, id: \.self) { Text($0.rotulo).tag($0) }
                }
                .frame(width: 240)
            }

            if arquivos.isEmpty {
                Text("Adicione uma ou mais imagens (PNG, JPEG, HEIC, TIFF) na ordem desejada.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 160)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            } else {
                List {
                    ForEach(Array(arquivos.enumerated()), id: \.offset) { indice, url in
                        HStack {
                            Text("\(indice + 1).")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                            Text(url.lastPathComponent)
                                .lineLimit(1)
                            Spacer()
                            Button { mover(indice, -1) } label: { Image(systemName: "arrow.up") }
                                .disabled(indice == 0)
                            Button { mover(indice, 1) } label: { Image(systemName: "arrow.down") }
                                .disabled(indice == arquivos.count - 1)
                            Button { arquivos.remove(at: indice) } label: { Image(systemName: "trash") }
                        }
                        .buttonStyle(.borderless)
                    }
                }
                .frame(height: 180)
            }

            if let erro {
                Text(erro).font(.caption).foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Cancelar", role: .cancel) { modelo.criandoPDFDeImagens = false }
                    .keyboardShortcut(.cancelAction)
                Button("Criar PDF…") { criar() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(arquivos.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 500)
    }

    private func escolherImagens() {
        let painel = NSOpenPanel()
        painel.allowedContentTypes = [.png, .jpeg, .tiff, .heic, .bmp, .gif]
        painel.allowsMultipleSelection = true
        if painel.runModal() == .OK {
            arquivos.append(contentsOf: painel.urls)
        }
    }

    private func mover(_ indice: Int, _ delta: Int) {
        let novo = indice + delta
        guard arquivos.indices.contains(indice), arquivos.indices.contains(novo) else { return }
        arquivos.swapAt(indice, novo)
    }

    private func criar() {
        erro = nil
        guard let dados = DocumentModel.criarPDFDeImagens(urls: arquivos, destino: destino) else {
            erro = "Não consegui gerar o PDF com as imagens escolhidas."
            return
        }
        let painel = NSSavePanel()
        painel.allowedContentTypes = [.pdf]
        painel.nameFieldStringValue = "Imagens.pdf"
        guard painel.runModal() == .OK, let destinoURL = painel.url else { return }
        do {
            try dados.write(to: destinoURL)
            modelo.criandoPDFDeImagens = false
            modelo.abrir(destinoURL)
        } catch {
            self.erro = "Não consegui salvar o PDF: \(error.localizedDescription)"
        }
    }
}

/// Folha: Comprimir PDF com prévia de tamanho antes/depois e confirmação antes de sobrescrever.
struct ComprimirPDFView: View {
    @EnvironmentObject var modelo: DocumentModel
    @State private var nivel: NivelCompressao = .medio
    @State private var resultado: (dados: Data, tamanhoAntes: Int64, tamanhoDepois: Int64)?
    @State private var confirmandoSubstituir = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Comprimir PDF")
                .font(.headline)

            Picker("Nível", selection: $nivel) {
                ForEach(NivelCompressao.allCases, id: \.self) { Text($0.rotulo).tag($0) }
            }
            .pickerStyle(.segmented)
            Text(nivel.descricao)
                .font(.caption)
                .foregroundStyle(.secondary)
            Label("As páginas viram imagem: o texto deixa de ser selecionável e pesquisável, e notas, links e campos de formulário são perdidos. O original só muda se você escolher Substituir.", systemImage: "exclamationmark.triangle")
                .font(.caption)
                .foregroundStyle(.orange)

            if let resultado {
                let reducao = Imagens.reducaoPercentual(antes: resultado.tamanhoAntes, depois: resultado.tamanhoDepois)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tamanho atual: \(Imagens.formatarTamanho(resultado.tamanhoAntes))")
                    Text("Tamanho estimado: \(Imagens.formatarTamanho(resultado.tamanhoDepois)) (\(reducao >= 0 ? "-\(reducao)%" : "+\(-reducao)%"))")
                        .fontWeight(.semibold)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            } else {
                ProgressView("Calculando tamanho…")
                    .controlSize(.small)
            }

            if modelo.document?.isEncrypted == true {
                Label("A cópia comprimida sai sem senha. Proteja-a de novo em Proteger > Senha…", systemImage: "lock.open")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Spacer()
                Button("Cancelar", role: .cancel) { modelo.comprimindo = false }
                    .keyboardShortcut(.cancelAction)
                if modelo.url != nil && modelo.document?.isEncrypted != true {
                    Button("Substituir atual…") { confirmandoSubstituir = true }
                        .disabled(resultado == nil)
                }
                Button("Salvar como…") {
                    guard let dados = resultado?.dados else { return }
                    modelo.comprimindo = false
                    modelo.aplicarPDFComprimido(dados, substituirAtual: false)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(resultado == nil)
            }
        }
        .padding(20)
        .frame(width: 440)
        .onAppear { recalcular() }
        .onChange(of: nivel) { _ in recalcular() }
        .alert("Substituir o arquivo atual?", isPresented: $confirmandoSubstituir) {
            Button("Cancelar", role: .cancel) {}
            Button("Substituir", role: .destructive) {
                guard let dados = resultado?.dados else { return }
                modelo.comprimindo = false
                modelo.aplicarPDFComprimido(dados, substituirAtual: true)
            }
        } message: {
            Text("O arquivo original será substituído pela versão comprimida.")
        }
    }

    private func recalcular() {
        resultado = modelo.gerarPDFComprimido(nivel: nivel)
    }
}

/// Folha: Ajustar cores (tons de cinza e inverter cores), aplicado com ⌘Z.
struct AjustarCoresView: View {
    @EnvironmentObject var modelo: DocumentModel
    @State private var ajuste: AjusteCorPagina = .tonsDeCinza
    @State private var paginas = ""
    @State private var erro: String?

    private var intervaloValido: Bool {
        (try? Imagens.paginas(paginas, total: modelo.totalPaginas)) != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Ajustar cores")
                .font(.headline)
            Form {
                Picker("Ajuste", selection: $ajuste) {
                    ForEach(AjusteCorPagina.allCases, id: \.self) { Text($0.rotulo).tag($0) }
                }
                .pickerStyle(.segmented)
                TextField("Páginas (ex.: 1-3, 5; vazio = todas)", text: $paginas)
            }
            .formStyle(.grouped)

            Label("As páginas ajustadas viram imagem: o texto delas deixa de ser selecionável e pesquisável. ⌘Z desfaz.", systemImage: "exclamationmark.triangle")
                .font(.caption)
                .foregroundStyle(.orange)

            if let erro {
                Text(erro).font(.caption).foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Cancelar", role: .cancel) { modelo.ajustandoCores = false }
                    .keyboardShortcut(.cancelAction)
                Button("Aplicar") { aplicar() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!intervaloValido)
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    private func aplicar() {
        erro = nil
        do {
            _ = try modelo.aplicarAjusteCor(ajuste, paginasTexto: paginas)
            modelo.ajustandoCores = false
        } catch let e as ErroIntervalo {
            erro = e.mensagem
        } catch {
            erro = "Não consegui ajustar as cores: \(error.localizedDescription)"
        }
    }
}
