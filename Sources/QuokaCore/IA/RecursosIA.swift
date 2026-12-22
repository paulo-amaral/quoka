import Foundation

/// Interruptores de recursos de IA. Ficam desligados até o ADR de provedores de assinatura ser aprovado.
public enum RecursosIA {
    /// Login real com ChatGPT ou Claude via Claude Code. Desligado: os cartões mostram o estado, sem conectar.
    public static let loginAssinatura = false
}
