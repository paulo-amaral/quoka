import Foundation

/// Regras para senhas de PDF. A senha nunca é guardada aqui: só é validada.
public enum RegrasSenha {
    public enum Erro: Error, Equatable {
        case vazia
        case confirmacaoDiferente

        public var mensagem: String {
            switch self {
            case .vazia: return "Digite uma senha."
            case .confirmacaoDiferente: return "As senhas não são iguais."
            }
        }
    }

    /// Valida uma senha nova e a confirmação. Espaços nas pontas contam como caracteres.
    public static func validar(senha: String, confirmacao: String) -> Erro? {
        if senha.isEmpty { return .vazia }
        if senha != confirmacao { return .confirmacaoDiferente }
        return nil
    }
}
