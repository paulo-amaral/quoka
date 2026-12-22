import Foundation
import AppKit
import QuokaCore

/// Descobre quais provedores estão prontos, escolhe um e pede autorização antes de enviar texto para fora.
@MainActor
enum Disponibilidade {
    static func atual() async -> DisponibilidadeIA {
        let capacidades = Capabilities(onDeviceAI: EstadoAparelho.verificar().disponivel)
        let ollama = await ollamaRodando() && !PreferenciasIA.ollamaModelo.isEmpty
        let lmStudio = await (lmStudioModelos() != nil) && !PreferenciasIA.lmStudioModelo.isEmpty
        let openAI = Chaveiro.existe(conta: .openAI)
        let anthropic = Chaveiro.existe(conta: .anthropic)
        let api = FormatoCompativel.urlChat(base: PreferenciasIA.apiEndereco) != nil
            && !PreferenciasIA.apiModelo.isEmpty
        let claudeCode = await ClaudeCodeLocal.estado()?.entrou == true
        return DisponibilidadeIA(
            aparelho: capacidades.onDeviceAI,
            ollama: ollama,
            lmStudio: lmStudio,
            openAI: openAI,
            anthropic: anthropic,
            apiConfigurada: api,
            chatGPT: ContaChatGPT.compartilhada.entrou,
            claudeCode: claudeCode
        )
    }

    /// Ollama responde em /api/tags. Tempo curto, para não travar a escolha.
    static func ollamaRodando() async -> Bool {
        guard let url = FormatoOllama.url(base: PreferenciasIA.ollamaEndereco, caminho: "/api/tags") else { return false }
        var pedido = URLRequest(url: url)
        pedido.timeoutInterval = 1.5
        do {
            let (_, resposta) = try await URLSession.shared.data(for: pedido)
            return (resposta as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }

    /// LM Studio lista modelos em GET /v1/models.
    static func lmStudioModelos(base: String? = nil) async -> [String]? {
        guard let url = FormatoCompativel.urlModels(base: base ?? PreferenciasIA.lmStudioEndereco) else { return nil }
        var pedido = URLRequest(url: url)
        pedido.timeoutInterval = 1.5
        do {
            let (dados, resposta) = try await URLSession.shared.data(for: pedido)
            guard (resposta as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return try FormatoCompativel.modelosDaResposta(dados)
        } catch {
            return nil
        }
    }

    /// Provedor para uma pergunta ou resumo. Antes de enviar texto para fora do Mac, pede permissão.
    static func escolherProvedor() async throws -> ProvedorIA {
        let modo = PreferenciasIA.modo
        let disponibilidade = await atual()
        guard let tipo = EscolhaIA.escolher(modo: modo, disponibilidade: disponibilidade) else {
            switch modo {
            case .automatico:
                throw ErroIA.indisponivel("Nenhum provedor de IA está pronto. Use Apple Intelligence, Ollama, LM Studio, sua assinatura do ChatGPT ou do Claude, ou uma chave de API em Preferências (⌘,).")
            case .aparelho:
                throw ErroIA.indisponivel(EstadoAparelho.verificar().motivo)
            case .ollama:
                if PreferenciasIA.ollamaModelo.isEmpty {
                    throw ErroIA.naoConfigurado(modo.nome)
                }
                throw ErroIA.indisponivel("Abra o Ollama e ligue o servidor local.")
            case .lmStudio:
                if PreferenciasIA.lmStudioModelo.isEmpty {
                    throw ErroIA.naoConfigurado(modo.nome)
                }
                throw ErroIA.indisponivel("Abra o LM Studio e ligue o servidor local.")
            case .openAI, .anthropic, .apiUsuario:
                throw ErroIA.naoConfigurado(modo.nome)
            case .chatGPT:
                throw ErroIA.indisponivel("Entre com o ChatGPT em Preferências (⌘,).")
            case .claudeCode:
                throw ErroIA.indisponivel(ClaudeCodeLocal.executavel() == nil
                    ? "Instale o Claude Code e entre com a sua assinatura do Claude. Veja Preferências (⌘,)."
                    : "Entre no Claude Code com a sua assinatura do Claude em Preferências (⌘,).")
            }
        }
        let provedor = try FabricaProvedor.criar(tipo)
        let sai = PreferenciasIA.saiDoMac(tipo)
        if sai, let destino = FabricaProvedor.urlDestino(para: tipo) {
            if EscolhaIA.exigeAutorizacao(tipo, jaAutorizado: PreferenciasIA.autorizadoPara(destino), saiDoMac: sai) {
                guard Autorizacao.pedirEnvio(para: destino, provedor: tipo.nome, assinatura: [.chatGPT, .claudeCode].contains(tipo)) else {
                    throw ErroIA.consentimentoNecessario
                }
                PreferenciasIA.autorizar(destino)
            }
        }
        return provedor
    }

    /// Mensagem curta para o botão "Testar conexão". Envia só uma frase de teste, nunca trechos do PDF.
    static func testarAtual() async -> String {
        let disponibilidade = await atual()
        guard let tipo = EscolhaIA.escolher(modo: PreferenciasIA.modo, disponibilidade: disponibilidade) else {
            return "Nenhum provedor pronto. Confira as opções acima."
        }
        do {
            let provedor = try FabricaProvedor.criar(tipo)
            _ = try await provedor.responder(QuokaCore.Prompt(sistema: "Responda em uma palavra.", usuario: "Diga: ok"))
            return "Conectado: \(tipo.nome). Resposta recebida."
        } catch let erro as ErroIA {
            return erro.mensagem
        } catch {
            return "Não consegui conectar: \(error.localizedDescription)"
        }
    }
}

/// Pergunta de autorização antes de o texto do PDF sair do Mac.
@MainActor
enum Autorizacao {
    static func pedirEnvio(para destino: URL, provedor: String, assinatura: Bool) -> Bool {
        let servico = destino.host ?? destino.absoluteString
        let alerta = NSAlert()
        alerta.alertStyle = .warning
        alerta.messageText = "Enviar o texto do PDF para \(provedor)?"
        alerta.informativeText = "Os trechos do documento que você perguntar ou resumir serão enviados para \(servico), \(assinatura ? "pela sua assinatura" : "usando a sua chave de API"). Depois disso, o texto segue as regras desse serviço. No Quoka, as perguntas e respostas ficam no histórico deste Mac até você apagar em Preferências."
        alerta.addButton(withTitle: "Permitir")
        alerta.addButton(withTitle: "Cancelar")
        return alerta.runModal() == .alertFirstButtonReturn
    }
}
