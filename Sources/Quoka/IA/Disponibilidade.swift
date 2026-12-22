import Foundation
import AppKit
import QuokaCore

/// Descobre quais provedores estão prontos, escolhe um e pede autorização antes de enviar texto para fora.
@MainActor
enum Disponibilidade {
    static func atual() async -> DisponibilidadeIA {
        let capacidades = Capabilities(onDeviceAI: EstadoAparelho.verificar().disponivel)
        let ollama = await ollamaRodando() && !PreferenciasIA.ollamaModelo.isEmpty
        let api = FormatoCompativel.urlChat(base: PreferenciasIA.apiEndereco) != nil
            && !PreferenciasIA.apiModelo.isEmpty
            && Chaveiro.existe()
        return DisponibilidadeIA(aparelho: capacidades.onDeviceAI, ollama: ollama, apiConfigurada: api)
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

    /// Provedor para uma pergunta ou resumo. Antes de enviar texto para fora do Mac, pede permissão.
    static func escolherProvedor() async throws -> ProvedorIA {
        let modo = PreferenciasIA.modo
        let disponibilidade = await atual()
        guard let tipo = EscolhaIA.escolher(modo: modo, disponibilidade: disponibilidade) else {
            switch modo {
            case .automatico:
                throw ErroIA.indisponivel("Nenhum provedor de IA está pronto. Use uma destas opções: Apple Intelligence (macOS 26 ou mais novo, com a função ligada), Ollama rodando neste Mac ou uma chave de API própria. Configure em Preferências (⌘,). O resto do app funciona normalmente.")
            case .aparelho:
                throw ErroIA.indisponivel(EstadoAparelho.verificar().motivo)
            case .ollama, .apiUsuario:
                throw ErroIA.naoConfigurado(modo.nome)
            }
        }
        let provedor = try FabricaProvedor.criar(tipo)
        if tipo.saiDoMac, let destino = FormatoCompativel.urlChat(base: PreferenciasIA.apiEndereco) {
            if EscolhaIA.exigeAutorizacao(tipo, jaAutorizado: PreferenciasIA.autorizadoPara(destino)) {
                guard Autorizacao.pedirEnvio(para: destino) else { throw ErroIA.consentimentoNecessario }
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
    static func pedirEnvio(para destino: URL) -> Bool {
        let servico = destino.host ?? destino.absoluteString
        let alerta = NSAlert()
        alerta.alertStyle = .warning
        alerta.messageText = "Enviar o texto do PDF para fora deste Mac?"
        alerta.informativeText = "Os trechos do documento que você perguntar ou resumir serão enviados para \(servico), usando a sua chave de API. Depois disso, o texto segue as regras desse serviço. O Quoka não guarda esse texto. O Apple Intelligence e o Ollama neste Mac não enviam nada para fora."
        alerta.addButton(withTitle: "Permitir")
        alerta.addButton(withTitle: "Cancelar")
        return alerta.runModal() == .alertFirstButtonReturn
    }
}
