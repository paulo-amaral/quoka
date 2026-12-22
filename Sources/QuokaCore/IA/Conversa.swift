import Foundation

/// Uma mensagem da conversa com a IA: pergunta do usuário ou resposta.
public struct MensagemIA: Codable, Equatable, Sendable, Identifiable {
    public enum Papel: String, Codable, Sendable, Equatable { case usuario, assistente }

    public let id: UUID
    public let papel: Papel
    public var texto: String
    /// Motivo de falha, mostrado dentro da bolha com uma ação.
    public var erro: String?
    /// Ação do botão dentro da bolha de erro.
    public var acaoErro: AcaoErroIA?
    /// Verdadeiro enquanto a resposta ainda chega.
    public var pendente: Bool

    public init(id: UUID = UUID(), papel: Papel, texto: String, erro: String? = nil, acaoErro: AcaoErroIA? = nil, pendente: Bool = false) {
        self.id = id
        self.papel = papel
        self.texto = texto
        self.erro = erro
        self.acaoErro = acaoErro
        self.pendente = pendente
    }
}

/// Conversa com a IA sobre um documento. Só guarda estado; quem chama o provedor é o app.
public struct Conversa: Equatable, Sendable {
    public private(set) var mensagens: [MensagemIA] = []

    public init() {}

    public var vazia: Bool { mensagens.isEmpty }

    /// Há uma resposta chegando.
    public var ocupada: Bool { mensagens.last?.pendente == true }

    /// Texto da última resposta concluída, para copiar.
    public var ultimaResposta: String? {
        mensagens.last(where: { $0.papel == .assistente && !$0.pendente && $0.erro == nil && !$0.texto.isEmpty })?.texto
    }

    /// Acrescenta a pergunta e uma resposta pendente. Devolve nil se a pergunta estiver vazia.
    @discardableResult
    public mutating func enviarPergunta(_ texto: String) -> UUID? {
        let limpa = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpa.isEmpty else { return nil }
        mensagens.append(MensagemIA(papel: .usuario, texto: limpa))
        let resposta = MensagemIA(papel: .assistente, texto: "", pendente: true)
        mensagens.append(resposta)
        return resposta.id
    }

    /// Acrescenta texto à resposta pendente.
    public mutating func acrescentar(_ trecho: String) {
        guard let i = indicePendente() else { return }
        mensagens[i].texto += trecho
    }

    /// Troca o texto da resposta pendente (ex.: resumo pronto de uma vez).
    public mutating func definirResposta(_ texto: String) {
        guard let i = indicePendente() else { return }
        mensagens[i].texto = texto
    }

    /// Termina a resposta. Sem texto, a bolha vazia some.
    public mutating func concluir() {
        guard let i = indicePendente() else { return }
        mensagens[i].pendente = false
        if mensagens[i].texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && mensagens[i].erro == nil {
            mensagens.remove(at: i)
        }
    }

    /// Termina com falha. A bolha mostra o motivo; a pergunta continua na conversa.
    public mutating func falhar(_ motivo: String, acao: AcaoErroIA = .preferencias) {
        guard let i = indicePendente() else { return }
        mensagens[i].pendente = false
        mensagens[i].erro = motivo
        mensagens[i].acaoErro = acao
    }

    /// Para a resposta. O texto parcial fica; sem texto, a bolha some.
    public mutating func parar() {
        concluir()
    }

    /// Apaga a conversa inteira.
    public mutating func limpar() {
        mensagens = []
    }

    /// Substitui a conversa por mensagens previamente guardadas.
    public mutating func restaurar(_ salvas: [MensagemIA]) {
        mensagens = salvas
    }

    private func indicePendente() -> Int? {
        mensagens.lastIndex(where: { $0.pendente })
    }
}
