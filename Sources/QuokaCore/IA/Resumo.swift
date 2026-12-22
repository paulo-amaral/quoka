import Foundation

/// Divide itens em lotes que cabem no orçamento. Um item maior que o orçamento vai sozinho no seu lote.
public enum Lotes {
    public static func agrupar<T>(_ itens: [T], tamanho: (T) -> Int, orcamento: Int) -> [[T]] {
        var lotes: [[T]] = []
        var atual: [T] = []
        var usados = 0
        for item in itens {
            let t = tamanho(item)
            if !atual.isEmpty && usados + t > orcamento {
                lotes.append(atual)
                atual = []
                usados = 0
            }
            atual.append(item)
            usados += t
        }
        if !atual.isEmpty { lotes.append(atual) }
        return lotes
    }
}

/// Resumo em etapas: lotes de páginas, depois junção dos resumos parciais (map-reduce simples).
public enum Resumidor {
    /// Espaço reservado para as regras e a pergunta, fora do texto dos trechos.
    public static let margemInstrucoes = 1500
    static let profundidadeMaxima = 4

    public static func resumir(_ trechos: [Trecho], provedor: ProvedorIA) async throws -> String {
        guard !trechos.isEmpty else { throw ErroIA.semTexto }
        let orcamento = max(provedor.orcamentoCaracteres - margemInstrucoes, 500)
        let lotes = Lotes.agrupar(trechos, tamanho: { $0.texto.count }, orcamento: orcamento)
        if lotes.count == 1 {
            return try await chamar(Montagem.resumo(lotes[0]), provedor)
        }
        var parciais: [String] = []
        for lote in lotes {
            parciais.append(try await chamar(Montagem.resumo(lote), provedor))
        }
        return try await juntar(parciais, orcamento: orcamento, provedor: provedor, profundidade: 1)
    }

    private static func juntar(_ parciais: [String], orcamento: Int, provedor: ProvedorIA, profundidade: Int) async throws -> String {
        let total = parciais.reduce(0) { $0 + $1.count } + 40 * max(parciais.count - 1, 0)
        if total <= orcamento || parciais.count == 1 {
            return try await chamar(Montagem.resumoFinal(parciais), provedor)
        }
        guard profundidade < profundidadeMaxima else { throw ErroIA.orcamentoExcedido }
        let grupos = Lotes.agrupar(parciais, tamanho: { $0.count }, orcamento: orcamento)
        var novos: [String] = []
        for grupo in grupos {
            novos.append(try await chamar(Montagem.resumoFinal(grupo), provedor))
        }
        return try await juntar(novos, orcamento: orcamento, provedor: provedor, profundidade: profundidade + 1)
    }

    static func chamar(_ prompt: Prompt, _ provedor: ProvedorIA) async throws -> String {
        let texto = try await provedor.responder(prompt).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !texto.isEmpty else { throw ErroIA.respostaVazia }
        return texto
    }
}
