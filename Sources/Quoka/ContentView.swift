import SwiftUI
import PDFKit

struct ContentView: View {
    @EnvironmentObject var modelo: DocumentModel

    var body: some View {
        VStack(spacing: 0) {
            BarraSuperior()
            Divider()
            HStack(spacing: 0) {
                if modelo.barraLateralVisivel {
                    BarraLateral()
                    Divider()
                }
                ZStack(alignment: .topTrailing) {
                    ZStack(alignment: .bottom) {
                        PDFKitView(modelo: modelo)
                            .opacity(modelo.organizando ? 0 : 1)
                            .allowsHitTesting(!modelo.organizando && !modelo.desenho.ativo)
                        if modelo.desenho.ativo && modelo.document != nil && !modelo.organizando {
                            OverlayDesenho(modelo: modelo)
                        }
                        if let colocacao = modelo.colocando, modelo.document != nil, !modelo.organizando {
                            ColocarAssinaturaView(colocacao: colocacao)
                        }
                        if modelo.organizando && modelo.document != nil {
                            ModoOrganizar()
                        } else if modelo.document == nil {
                            VStack(spacing: 12) {
                                Text("Arraste um PDF aqui ou pressione ⌘O")
                                    .foregroundStyle(.secondary)
                                Button("Abrir PDF…") { modelo.abrirPainel() }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color(nsColor: .textBackgroundColor))
                        } else {
                            BarraInferior()
                                .padding(.bottom, 16)
                        }
                    }
                    if modelo.buscaVisivel {
                        BarraBusca()
                            .padding(12)
                    }
                }
                .overlay(alignment: .top) {
                    if modelo.desenho.ativo && modelo.document != nil && !modelo.organizando {
                        BarraDesenho()
                            .padding(.top, 12)
                    } else if let progresso = modelo.ocrProgresso {
                        HStack(spacing: 10) {
                            ProgressView(value: progresso)
                                .frame(width: 200)
                                .accessibilityLabel("Reconhecendo texto")
                                .accessibilityValue("\(Int(progresso * 100)) por cento")
                            Text("Reconhecendo texto… \(Int(progresso * 100))%")
                                .monospacedDigit()
                            Button("Cancelar") { modelo.cancelarOCR() }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.regularMaterial, in: Capsule())
                        .shadow(radius: 4, y: 2)
                        .padding(.top, 12)
                    }
                }
                if modelo.painelIAVisivel {
                    Divider()
                    PainelIAView(ia: modelo.ia)
                }
                if modelo.traducaoVisivel {
                    Divider()
                    if #available(macOS 15.0, *) {
                        TraducaoView()
                    }
                }
            }
        }
        .frame(minWidth: 800, minHeight: 600)
        .sheet(isPresented: $modelo.juntando) { JuntarPDFsView() }
        .sheet(isPresented: $modelo.protegendo) { ProtegerView().environmentObject(modelo) }
        .sheet(isPresented: $modelo.assinando) { AssinaturaView(armazem: modelo.armazem).environmentObject(modelo) }
        .sheet(isPresented: $modelo.marcando) { MarcarView().environmentObject(modelo) }
        .sheet(isPresented: $modelo.propriedades) { PropriedadesView().environmentObject(modelo) }
        .sheet(isPresented: $modelo.exportandoImagens) { ExportarImagensView().environmentObject(modelo) }
        .sheet(isPresented: $modelo.criandoPDFDeImagens) { ImagensParaPDFView().environmentObject(modelo) }
        .sheet(isPresented: $modelo.comprimindo) { ComprimirPDFView().environmentObject(modelo) }
        .sheet(isPresented: $modelo.ajustandoCores) { AjustarCoresView().environmentObject(modelo) }
        .background(GuardaFechamento(modelo: modelo).frame(width: 0, height: 0))
        .onAppear {
            Encerramento.registrar(modelo)
            AtalhosDesenho.instalar(modelo: modelo)
        }
        .alert(modelo.avisoTitulo, isPresented: Binding(get: { modelo.aviso != nil }, set: { if !$0 { modelo.aviso = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(modelo.aviso ?? "")
        }
        .onDrop(of: [.fileURL], isTargeted: nil) { provedores in
            _ = provedores.first?.loadObject(ofClass: URL.self) { url, _ in
                if let url {
                    DispatchQueue.main.async { modelo.abrir(url) }
                }
            }
            return true
        }
    }
}

private struct BarraSuperior: View {
    @EnvironmentObject var modelo: DocumentModel

    var body: some View {
        HStack(spacing: 12) {
            Button { modelo.barraLateralVisivel.toggle() } label: {
                Image(systemName: "sidebar.left")
            }
            .help(modelo.barraLateralVisivel ? "Ocultar barra lateral" : "Mostrar barra lateral")
            .accessibilityLabel("Mostrar ou ocultar barra lateral")

            Text(modelo.titulo + (modelo.temAlteracoes ? " •" : ""))
                .font(.headline)
                .lineLimit(1)

            Spacer()

            Button {
                if modelo.desenho.ativo { modelo.sairDesenhar() } else { modelo.entrarDesenhar() }
            } label: {
                Image(systemName: modelo.desenho.ativo ? "pencil.tip.crop.circle.fill" : "pencil.tip.crop.circle")
            }
            .disabled(modelo.document == nil || modelo.organizando)
            .help(modelo.desenho.ativo ? "Sair de Desenhar (V / Esc)" : "Desenhar (D)")
            .accessibilityLabel("Desenhar")

            Button { modelo.alternarBusca() } label: {
                Image(systemName: "magnifyingglass")
            }
            .help("Buscar (⌘F)")
            .accessibilityLabel("Buscar")
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }
}

private struct BarraInferior: View {
    @EnvironmentObject var modelo: DocumentModel
    @State private var textoPagina = ""

    var body: some View {
        HStack(spacing: 12) {
            Button { modelo.passo(-1) } label: { Image(systemName: "chevron.up") }
                .disabled(modelo.indicePagina <= 0)
                .help("Página anterior")
            Button { modelo.passo(1) } label: { Image(systemName: "chevron.down") }
                .disabled(modelo.indicePagina >= modelo.totalPaginas - 1)
                .help("Próxima página")

            HStack(spacing: 4) {
                TextField("Página", text: $textoPagina)
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.center)
                    .frame(width: 48)
                    .onSubmit {
                        modelo.digitouPagina(textoPagina)
                        textoPagina = "\(modelo.indicePagina + 1)"
                    }
                Text("de \(modelo.totalPaginas)")
                    .foregroundStyle(.secondary)
            }

            Divider().frame(height: 18)

            Button { modelo.zoom(aumentar: false) } label: { Image(systemName: "minus") }
                .help("Reduzir zoom (⌘−)")
            Text("\(modelo.percentualZoom)%")
                .monospacedDigit()
                .frame(width: 48)
            Button { modelo.zoom(aumentar: true) } label: { Image(systemName: "plus") }
                .help("Ampliar zoom (⌘+)")

            Divider().frame(height: 18)

            Button { modelo.girarPagina() } label: { Image(systemName: "arrow.clockwise") }
                .keyboardShortcut("r")
                .help("Girar página (⌘R)")
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: Capsule())
        .shadow(radius: 4, y: 2)
        .onAppear { textoPagina = "\(modelo.indicePagina + 1)" }
        .onChange(of: modelo.indicePagina) { nova in
            textoPagina = "\(nova + 1)"
        }
    }
}

private struct BarraBusca: View {
    @EnvironmentObject var modelo: DocumentModel
    @FocusState private var campoFocado: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Buscar no documento", text: $modelo.termoBusca)
                .textFieldStyle(.plain)
                .frame(width: 200)
                .focused($campoFocado)
                .onSubmit { modelo.proximoResultado() }
                .onChange(of: modelo.termoBusca) { _ in modelo.buscar() }
            Text(modelo.cursor.texto)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Button { modelo.resultadoAnterior() } label: { Image(systemName: "chevron.up") }
                .help("Resultado anterior")
            Button { modelo.proximoResultado() } label: { Image(systemName: "chevron.down") }
                .help("Próximo resultado")
            Button { modelo.fecharBusca() } label: { Image(systemName: "xmark") }
                .help("Fechar busca (Esc)")
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: 420)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .shadow(radius: 4, y: 2)
        .background(
            Button("") { modelo.fecharBusca() }
                .keyboardShortcut(.escape, modifiers: [])
                .frame(width: 0, height: 0)
                .opacity(0)
        )
        .onAppear { campoFocado = true }
    }
}

/// Atalhos D (entrar em Desenhar) e V (sair/selecionar), ignorados enquanto um campo de texto tem foco.
@MainActor
private enum AtalhosDesenho {
    private static var monitor: Any?

    static func instalar(modelo: DocumentModel) {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak modelo] evento in
            guard let modelo,
                  evento.modifierFlags.intersection([.command, .control, .option]).isEmpty,
                  let chars = evento.charactersIgnoringModifiers?.lowercased() else {
                return evento
            }
            if NSApp.keyWindow?.firstResponder is NSTextView || NSApp.keyWindow?.firstResponder is NSTextField {
                return evento
            }
            if chars == "d" && modelo.document != nil && !modelo.organizando {
                modelo.entrarDesenhar()
                return nil
            }
            if chars == "v" && modelo.desenho.ativo {
                modelo.sairDesenhar()
                return nil
            }
            return evento
        }
    }
}
