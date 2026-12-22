import SwiftUI
import QuokaCore

/// Preferências de IA (⌘,): provedor, locais (Ollama, LM Studio), APIs por chave e histórico.
struct PreferenciasIAView: View {
    @AppStorage(PreferenciasIA.chaveModo) private var modoBruto = ModoIA.automatico.rawValue
    @AppStorage(PreferenciasIA.chaveOllamaEndereco) private var ollamaEndereco = "http://localhost:11434"
    @AppStorage(PreferenciasIA.chaveOllamaModelo) private var ollamaModelo = ""
    @AppStorage(PreferenciasIA.chaveLMStudioEndereco) private var lmStudioEndereco = "http://localhost:1234/v1"
    @AppStorage(PreferenciasIA.chaveLMStudioModelo) private var lmStudioModelo = ""
    @AppStorage(PreferenciasIA.chaveOpenAIModelo) private var openAIModelo = "gpt-4o-mini"
    @AppStorage(PreferenciasIA.chaveAnthropicModelo) private var anthropicModelo = "claude-3-5-sonnet-latest"
    @AppStorage(PreferenciasIA.chaveApiEndereco) private var apiEndereco = ""
    @AppStorage(PreferenciasIA.chaveApiModelo) private var apiModelo = ""

    @State private var chaveOpenAI = ""
    @State private var temChaveOpenAI = Chaveiro.existe(conta: .openAI)
    @State private var chaveAnthropic = ""
    @State private var temChaveAnthropic = Chaveiro.existe(conta: .anthropic)
    @State private var chaveCompat = ""
    @State private var temChaveCompat = Chaveiro.existe(conta: .apiUsuario)

    @State private var modelosLMStudio: [String] = []
    @State private var resultadoTeste: String?
    @State private var testando = false
    @State private var estadoAparelho = EstadoAparelho.verificar().motivo
    @State private var contagemConversas = ArmazemConversas.contagem
    @State private var confirmandoApagarConversas = false

    private var modo: Binding<ModoIA> {
        Binding(
            get: { ModoIA(rawValue: modoBruto) ?? .automatico },
            set: { modoBruto = $0.rawValue }
        )
    }

    var body: some View {
        Form {
            Section("Provedor") {
                Picker("Usar", selection: modo) {
                    ForEach(ModoIA.allCases, id: \.self) { Text($0.nome).tag($0) }
                }
                Text("Automático tenta: Apple Intelligence, Ollama, LM Studio e, por último, APIs externas. Nada sai do Mac sem a sua permissão.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Apple Intelligence (no aparelho)") {
                Text(estadoAparelho)
                    .foregroundStyle(.secondary)
            }

            Section("Ollama (neste Mac)") {
                TextField("Endereço", text: $ollamaEndereco)
                TextField("Modelo instalado (ex.: llama3.2)", text: $ollamaModelo)
                Text("Só aceita endereços do próprio Mac (localhost).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("LM Studio") {
                TextField("Endereço", text: $lmStudioEndereco)
                HStack {
                    TextField("Modelo", text: $lmStudioModelo)
                    Button("Listar modelos") { listarLMStudio() }
                }
                if !modelosLMStudio.isEmpty {
                    Picker("Modelos encontrados", selection: $lmStudioModelo) {
                        ForEach(modelosLMStudio, id: \.self) { Text($0).tag($0) }
                    }
                }
                Text("Quando aponta para localhost, o texto não sai do Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("OpenAI (API)") {
                TextField("Modelo", text: $openAIModelo)
                campoChave(
                    texto: $chaveOpenAI,
                    salva: $temChaveOpenAI,
                    conta: .openAI,
                    rotulo: "OpenAI"
                )
            }

            Section("Anthropic (API)") {
                TextField("Modelo", text: $anthropicModelo)
                campoChave(
                    texto: $chaveAnthropic,
                    salva: $temChaveAnthropic,
                    conta: .anthropic,
                    rotulo: "Anthropic"
                )
            }

            Section("Compatível com OpenAI (URL própria)") {
                TextField("Endereço (ex.: https://api.exemplo.com/v1)", text: $apiEndereco)
                TextField("Modelo", text: $apiModelo)
                campoChave(
                    texto: $chaveCompat,
                    salva: $temChaveCompat,
                    conta: .apiUsuario,
                    rotulo: "Compatível (opcional)"
                )
            }

            Section("Conversas guardadas") {
                HStack {
                    Text(contagemConversas == 1 ? "1 conversa guardada" : "\(contagemConversas) conversas guardadas")
                    Spacer()
                    Button("Apagar todas…", role: .destructive) {
                        confirmandoApagarConversas = true
                    }
                    .disabled(contagemConversas == 0)
                }
                Text("As conversas ficam guardadas só neste Mac. PDFs protegidos por senha, falhas e respostas vazias não são guardados.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Teste") {
                Button("Testar conexão") { testar() }
                    .disabled(testando)
                Text("Envia só uma frase de teste ao provedor escolhido, nunca texto do PDF.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if testando {
                    ProgressView().controlSize(.small)
                }
                if let resultadoTeste {
                    Text(resultadoTeste)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 500, height: 680)
        .onAppear { contagemConversas = ArmazemConversas.contagem }
        .alert("Apagar todas as conversas?", isPresented: $confirmandoApagarConversas) {
            Button("Cancelar", role: .cancel) {}
            Button("Apagar todas", role: .destructive) {
                ArmazemConversas.apagarTodas()
                contagemConversas = 0
            }
        } message: {
            Text("As conversas guardadas neste Mac serão apagadas.")
        }
    }

    @ViewBuilder
    private func campoChave(texto: Binding<String>, salva: Binding<Bool>, conta: ContaChaveiro, rotulo: String) -> some View {
        SecureField(salva.wrappedValue ? "Chave salva (digite para trocar)" : "Chave (\(rotulo))", text: texto)
        HStack {
            Button("Salvar chave") {
                guard Chaveiro.salvar(texto.wrappedValue, conta: conta) else {
                    resultadoTeste = "Não consegui salvar a chave no Keychain. Tente de novo."
                    return
                }
                texto.wrappedValue = ""
                salva.wrappedValue = true
                resultadoTeste = "Chave salva no Keychain."
            }
            .disabled(texto.wrappedValue.isEmpty)
            Button("Apagar chave", role: .destructive) {
                Chaveiro.apagar(conta: conta)
                salva.wrappedValue = false
            }
            .disabled(!salva.wrappedValue)
        }
    }

    private func listarLMStudio() {
        resultadoTeste = nil
        Task {
            if let lista = await Disponibilidade.lmStudioModelos(base: lmStudioEndereco) {
                modelosLMStudio = lista
                if lmStudioModelo.isEmpty, let primeiro = lista.first {
                    lmStudioModelo = primeiro
                }
                resultadoTeste = lista.isEmpty ? "LM Studio ligado, mas nenhum modelo carregado." : "\(lista.count) modelo(s) encontrado(s) no LM Studio."
            } else {
                resultadoTeste = "Abra o LM Studio e ligue o servidor local."
            }
        }
    }

    private func testar() {
        testando = true
        resultadoTeste = nil
        Task {
            resultadoTeste = await Disponibilidade.testarAtual()
            testando = false
        }
    }
}
