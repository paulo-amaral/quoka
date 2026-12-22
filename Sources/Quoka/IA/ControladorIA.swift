import SwiftUI
import QuokaCore

/// Estado do painel "Perguntar ao PDF": pergunta, conversa, aviso e provedor usado.
@MainActor
final class ControladorIA: ObservableObject {
    @Published var pergunta = ""
    @Published private(set) var conversa = Conversa()
    @Published private(set) var ocupado = false
    /// Aviso fora da conversa (ex.: nenhum PDF aberto).
    @Published private(set) var aviso: String?
    @Published private(set) var usado: TipoProvedorIA?
    private var tarefa: Task<Void, Never>?

    /// Envia uma pergunta (ou pedido) e roda a operação. Uma nova cancela a anterior. Erros viram bolha na conversa.
    func iniciar(pergunta texto: String, _ operacao: @escaping @MainActor (ControladorIA) async throws -> Void) {
        tarefa?.cancel()
        aviso = nil
        usado = nil
        conversa.enviarPergunta(texto)
        ocupado = true
        tarefa = Task { [weak self] in
            guard let self else { return }
            do {
                try await operacao(self)
                self.conversa.concluir()
            } catch let erro as ErroIA {
                self.conversa.falhar(erro.mensagem)
            } catch is CancellationError {
                self.conversa.parar()
            } catch {
                self.conversa.falhar("Não consegui concluir agora: \(error.localizedDescription)")
            }
            self.ocupado = false
            self.tarefa = nil
        }
    }

    func acrescentar(_ trecho: String) { conversa.acrescentar(trecho) }
    func definir(_ texto: String) { conversa.definirResposta(texto) }
    func marcarUsado(_ tipo: TipoProvedorIA) { usado = tipo }

    /// Último texto que o provedor devolveu nesta rodada (para checar resposta vazia).
    var textoAtual: String { conversa.mensagens.last?.texto ?? "" }

    func avisar(_ texto: String) {
        tarefa?.cancel()
        ocupado = false
        aviso = texto
    }

    func parar() { tarefa?.cancel() }

    /// Nova conversa. Não faz nada enquanto há resposta chegando.
    func novaConversa() {
        guard !ocupado else { return }
        conversa.limpar()
        usado = nil
        aviso = nil
    }
}
