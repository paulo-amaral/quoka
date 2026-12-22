import Foundation
import QuokaCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Modelo do próprio aparelho (Apple Foundation Models). Exige macOS 26 e Apple Intelligence ligada.
/// Nada sai do Mac por este provedor. Compila também no macOS 13, onde simplesmente não é usado.
@available(macOS 26.0, *)
struct ProvedorAparelho: ProvedorIA {
    let tipo = TipoProvedorIA.aparelho
    /// Contexto do modelo é curto (cerca de 4 mil tokens). Deixa folga para regras e resposta.
    let orcamentoCaracteres = 6000

    func responder(_ prompt: QuokaCore.Prompt) async throws -> String {
        #if canImport(FoundationModels)
        do {
            let sessao = LanguageModelSession(model: .default, instructions: prompt.sistema)
            let resposta = try await sessao.respond(to: prompt.usuario)
            return resposta.content
        } catch {
            throw Rede.traduzir(error)
        }
        #else
        throw ErroIA.indisponivel("Este app foi compilado sem o framework Foundation Models.")
        #endif
    }

    func transmitir(_ prompt: QuokaCore.Prompt) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuacao in
            let tarefa = Task {
                #if canImport(FoundationModels)
                do {
                    let sessao = LanguageModelSession(model: .default, instructions: prompt.sistema)
                    // O modelo entrega o texto acumulado; aqui sai só o trecho novo.
                    var ate = ""
                    for try await parcial in sessao.streamResponse(to: prompt.usuario) {
                        try Task.checkCancellation()
                        let texto = parcial.content
                        if texto.hasPrefix(ate) {
                            let novo = String(texto.dropFirst(ate.count))
                            if !novo.isEmpty { continuacao.yield(novo) }
                        }
                        ate = texto
                    }
                    continuacao.finish()
                } catch {
                    continuacao.finish(throwing: Rede.traduzir(error))
                }
                #else
                continuacao.finish(throwing: ErroIA.indisponivel("Este app foi compilado sem o framework Foundation Models."))
                #endif
            }
            continuacao.onTermination = { _ in tarefa.cancel() }
        }
    }
}

/// Estado do modelo do aparelho, com a explicação para o usuário.
enum EstadoAparelho {
    static func verificar() -> (disponivel: Bool, motivo: String) {
        if #available(macOS 26.0, *) {
            return verificarNovo()
        }
        return (false, "Requer macOS 26 ou mais novo, com Apple Intelligence.")
    }

    @available(macOS 26.0, *)
    private static func verificarNovo() -> (disponivel: Bool, motivo: String) {
        #if canImport(FoundationModels)
        switch SystemLanguageModel.default.availability {
        case .available:
            return (true, "Pronto neste Mac.")
        case .unavailable(.deviceNotEligible):
            return (false, "Este Mac não suporta Apple Intelligence.")
        case .unavailable(.appleIntelligenceNotEnabled):
            return (false, "Ative a Apple Intelligence em Ajustes do Sistema.")
        case .unavailable(.modelNotReady):
            return (false, "O modelo do aparelho ainda está sendo preparado. Tente mais tarde.")
        case .unavailable(_):
            return (false, "Apple Intelligence indisponível agora.")
        }
        #else
        return (false, "Este app foi compilado sem o framework Foundation Models.")
        #endif
    }
}
