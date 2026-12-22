import Foundation
import QuokaCore

/// Persistência local das conversas de IA por documento, em UserDefaults (só neste Mac).
enum ArmazemConversas {
    static let chave = "ia.historicoConversas"

    static func ler() -> HistoricoConversas {
        guard let dados = UserDefaults.standard.data(forKey: chave),
              let salvo = try? JSONDecoder().decode(HistoricoConversas.self, from: dados) else {
            return HistoricoConversas()
        }
        return salvo
    }

    private static func gravar(_ historico: HistoricoConversas) {
        if let dados = try? JSONEncoder().encode(historico) {
            UserDefaults.standard.set(dados, forKey: chave)
        }
    }

    static var contagem: Int { ler().contagem }

    static func carregar(chaveDocumento: String, protegidoPorSenha: Bool) -> [MensagemIA] {
        ler().carregar(chave: chaveDocumento, protegidoPorSenha: protegidoPorSenha)
    }

    static func salvar(chaveDocumento: String, mensagens: [MensagemIA], protegidoPorSenha: Bool) {
        var historico = ler()
        historico.salvar(chave: chaveDocumento, mensagens: mensagens, protegidoPorSenha: protegidoPorSenha)
        gravar(historico)
    }

    static func apagarTodas() {
        UserDefaults.standard.removeObject(forKey: chave)
    }
}
