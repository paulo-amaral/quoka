import SwiftUI
import QuokaCore

/// Preferências de IA (⌘,): provedor, Ollama, chave de API e teste de conexão.
struct PreferenciasIAView: View {
    @AppStorage(PreferenciasIA.chaveModo) private var modoBruto = ModoIA.automatico.rawValue
    @AppStorage(PreferenciasIA.chaveOllamaEndereco) private var ollamaEndereco = "http://localhost:11434"
    @AppStorage(PreferenciasIA.chaveOllamaModelo) private var ollamaModelo = ""
    @AppStorage(PreferenciasIA.chaveApiEndereco) private var apiEndereco = ""
    @AppStorage(PreferenciasIA.chaveApiModelo) private var apiModelo = ""

    @State private var chave = ""
    @State private var chaveSalva = Chaveiro.existe()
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
                Text("Automático tenta, nesta ordem: Apple Intelligence, Ollama neste Mac e, por último, sua chave de API. Texto do PDF só sai do Mac pela chave de API, e só depois da sua permissão.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Apple Intelligence (no aparelho)") {
                Text(estadoAparelho)
                    .foregroundStyle(.secondary)
            }

            Section("Ollama (neste Mac)") {
                TextField("Endereço", text: $ollamaEndereco)
                TextField("Modelo instalado (ex.: o nome que aparece em ollama list)", text: $ollamaModelo)
                Text("Só aceita endereços do próprio Mac (localhost). Nada é instalado pelo Quoka.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Chave de API própria") {
                TextField("Endereço (ex.: https://api.exemplo.com/v1)", text: $apiEndereco)
                TextField("Modelo", text: $apiModelo)
                SecureField(chaveSalva ? "Chave salva (digite para trocar)" : "Chave", text: $chave)
                HStack {
                    Button("Salvar chave") { salvarChave() }
                        .disabled(chave.isEmpty)
                    Button("Apagar chave", role: .destructive) {
                        Chaveiro.apagar()
                        chaveSalva = false
                    }
                    .disabled(!chaveSalva)
                }
                Text("A chave fica no Keychain do macOS. Não é gravada em arquivos, preferências comuns nem registros.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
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

            if RecursosIA.loginAssinatura {
                Section("ChatGPT") {
                    Button("Terminar sessão do ChatGPT", role: .destructive) {
                        Chaveiro.apagar()
                        resultadoTeste = "Sessão do ChatGPT encerrada."
                    }
                    Text("Apaga os tokens do Keychain do macOS.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Teste") {
                Button("Testar conexão") { testar() }
                    .disabled(testando)
                Text("Envia só uma frase curta de teste ao endereço configurado, nunca texto do PDF.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if testando {
                    ProgressView().controlSize(.small)
                }
                if let resultadoTeste {
                    Text(resultadoTeste)
                }
                Text("O teste envia só uma frase de teste. Nenhum trecho do PDF é enviado.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 640)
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

    private func salvarChave() {
        guard Chaveiro.salvar(chave) else {
            resultadoTeste = "Não consegui salvar a chave no Keychain. Tente de novo."
            return
        }
        chave = ""
        chaveSalva = true
        resultadoTeste = "Chave salva no Keychain."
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
