import Foundation

/// Histórico local de conversas de IA por documento (B1–B3).
/// PDFs protegidos por senha nunca são guardados; falhas e respostas vazias são filtradas ao gravar.
public struct HistoricoConversas: Codable, Equatable, Sendable {
    public private(set) var porDocumento: [String: [MensagemIA]]
    /// Documentos do mais antigo para o mais recente; usado para descartar os antigos.
    private var ordem: [String]?

    /// Limites para o histórico não crescer sem fim.
    public static let maxDocumentos = 30
    public static let maxMensagensPorDocumento = 40

    public init(porDocumento: [String: [MensagemIA]] = [:]) {
        self.porDocumento = porDocumento
    }

    /// Quantos documentos têm conversa guardada.
    public var contagem: Int { porDocumento.count }

    /// Mantém apenas pares válidos de pergunta + resposta concluída, sem erros nem respostas vazias.
    public static func filtrarParaGuardar(_ mensagens: [MensagemIA]) -> [MensagemIA] {
        var saida: [MensagemIA] = []
        var i = 0
        while i < mensagens.count {
            let atual = mensagens[i]
            if atual.papel == .usuario {
                let pergunta = atual.texto.trimmingCharacters(in: .whitespacesAndNewlines)
                if !pergunta.isEmpty, i + 1 < mensagens.count {
                    let prox = mensagens[i + 1]
                    let respostaValida = prox.papel == .assistente
                        && !prox.pendente
                        && prox.erro == nil
                        && !prox.texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    if respostaValida {
                        saida.append(atual)
                        saida.append(prox)
                    }
                    i += 2
                    continue
                }
            }
            i += 1
        }
        return saida
    }

    /// Guarda a conversa filtrada para o documento. Ignora PDFs protegidos por senha.
    public mutating func salvar(chave: String, mensagens: [MensagemIA], protegidoPorSenha: Bool) {
        guard !protegidoPorSenha, !chave.isEmpty else { return }
        let limpas = Self.filtrarParaGuardar(mensagens)
        var lista = (ordem ?? Array(porDocumento.keys)).filter { $0 != chave }
        if limpas.isEmpty {
            porDocumento.removeValue(forKey: chave)
        } else {
            porDocumento[chave] = Array(limpas.suffix(Self.maxMensagensPorDocumento))
            lista.append(chave)
            while lista.count > Self.maxDocumentos {
                porDocumento.removeValue(forKey: lista.removeFirst())
            }
        }
        ordem = lista
    }

    /// Restaura a conversa do documento. PDFs protegidos por senha começam sempre vazios.
    public func carregar(chave: String, protegidoPorSenha: Bool) -> [MensagemIA] {
        guard !protegidoPorSenha, !chave.isEmpty else { return [] }
        return porDocumento[chave] ?? []
    }

    public mutating func remover(chave: String) {
        porDocumento.removeValue(forKey: chave)
        ordem?.removeAll { $0 == chave }
    }

    public mutating func apagarTodas() {
        porDocumento = [:]
        ordem = nil
    }
}
