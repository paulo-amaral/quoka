/// Recursos que dependem da versão do sistema ou do hardware.
/// A camada de app preenche os valores; a interface consulta aqui para ligar,
/// oferecer alternativa ou mostrar "requer macOS X".
public struct Capabilities: Equatable, Sendable {
    public var onDeviceAI: Bool      // Foundation Models (macOS 26 + Apple Intelligence)
    public var offlineTranslation: Bool // Translation (macOS 15+)

    public init(onDeviceAI: Bool = false, offlineTranslation: Bool = false) {
        self.onDeviceAI = onDeviceAI
        self.offlineTranslation = offlineTranslation
    }
}
