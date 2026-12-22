import SwiftUI
import QuokaCore

/// Estado do painel "Perguntar ao PDF": pergunta, resposta em andamento, aviso e provedor usado.
@MainActor
final class ControladorIA: ObservableObject {
    @Published var pergunta = ""
    @Published private(set) var resposta = ""
    @Published private(set) var ocupado = false
    @Published private(set) var aviso: String?
    @Published private(set) var usado: TipoProvedorIA?
    private var tarefa: Task<Void, Never>?

    /// Roda uma operação de IA. Uma nova cancela a anterior. Erros viram aviso na tela.
    func iniciar(_ operacao: @escaping @MainActor (ControladorIA) async throws -> Void) {
        tarefa?.cancel()
        resposta = ""
        aviso = nil
        usado = nil
        ocupado = true
        tarefa = Task { [weak self] in
            guard let self else { return }
            do {
                try await operacao(self)
            } catch let erro as ErroIA {
                self.aviso = erro.mensagem
            } catch is CancellationError {
                self.aviso = ErroIA.cancelado.mensagem
            } catch {
                self.aviso = "Não consegui concluir agora: \(error.localizedDescription)"
            }
            self.ocupado = false
            self.tarefa = nil
        }
    }

    func acrescentar(_ trecho: String) { resposta += trecho }
    func definir(_ texto: String) { resposta = texto }
    func marcarUsado(_ tipo: TipoProvedorIA) { usado = tipo }

    func avisar(_ texto: String) {
        tarefa?.cancel()
        ocupado = false
        aviso = texto
    }

    func parar() { tarefa?.cancel() }
}
