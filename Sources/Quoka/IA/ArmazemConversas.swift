import Foundation
import QuokaCore

/// Persistência local das conversas de IA por documento, num arquivo só deste usuário
/// (Application Support/Quoka, permissão 0600, fora dos backups). Nada sai do Mac.
enum ArmazemConversas {
    /// Chave antiga em UserDefaults; migrada e apagada na primeira leitura.
    static let chave = "ia.historicoConversas"

    private static var arquivo: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let pasta = base.appendingPathComponent("Quoka", isDirectory: true)
        try? FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        return pasta.appendingPathComponent("conversas-ia.json")
    }

    static func ler() -> HistoricoConversas {
        if let antigo = UserDefaults.standard.data(forKey: chave) {
            UserDefaults.standard.removeObject(forKey: chave)
            if let salvo = try? JSONDecoder().decode(HistoricoConversas.self, from: antigo) {
                gravar(salvo)
                return salvo
            }
        }
        guard let url = arquivo, let dados = try? Data(contentsOf: url),
              let salvo = try? JSONDecoder().decode(HistoricoConversas.self, from: dados) else {
            return HistoricoConversas()
        }
        return salvo
    }

    private static func gravar(_ historico: HistoricoConversas) {
        guard var url = arquivo, let dados = try? JSONEncoder().encode(historico) else { return }
        do {
            try dados.write(to: url, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
            var valores = URLResourceValues()
            valores.isExcludedFromBackup = true
            try url.setResourceValues(valores)
        } catch {
            // Sem log do conteúdo: a conversa pode ter trechos do PDF.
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
        if let url = arquivo { try? FileManager.default.removeItem(at: url) }
    }
}
