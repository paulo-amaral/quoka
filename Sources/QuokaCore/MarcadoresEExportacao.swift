import Foundation

/// Marcadores pessoais de página por documento (C3). Persistido localmente em UserDefaults.
public struct MarcadoresPagina: Codable, Equatable, Sendable {
    public private(set) var porDocumento: [String: [Int]]

    public init(porDocumento: [String: [Int]] = [:]) {
        self.porDocumento = porDocumento
    }

    public func estaMarcada(caminho: String, pagina: Int) -> Bool {
        porDocumento[caminho]?.contains(pagina) ?? false
    }

    public func paginasMarcadas(caminho: String) -> [Int] {
        (porDocumento[caminho] ?? []).sorted()
    }

    public mutating func alternar(caminho: String, pagina: Int) {
        guard !caminho.isEmpty, pagina >= 0 else { return }
        var lista = Set(porDocumento[caminho] ?? [])
        if lista.contains(pagina) {
            lista.remove(pagina)
        } else {
            lista.insert(pagina)
        }
        if lista.isEmpty {
            porDocumento.removeValue(forKey: caminho)
        } else {
            porDocumento[caminho] = lista.sorted()
        }
    }

    public mutating func limpar(caminho: String) {
        porDocumento.removeValue(forKey: caminho)
    }
}

/// Exportação simples de notas e páginas marcadas em Markdown (C2).
/// Inclui apenas as notas e os marcadores, sem dados extras.
public enum ExportacaoNotas {
    public static func markdown(anotacoes: [Anotacao], marcadas: [Int]) -> String {
        let ordenadas = anotacoes.sorted {
            if $0.pagina != $1.pagina { return $0.pagina < $1.pagina }
            if $0.retangulo.y != $1.retangulo.y { return $0.retangulo.y > $1.retangulo.y }
            return $0.retangulo.x < $1.retangulo.x
        }
        let paginasOrdenadas = Set(marcadas.filter { $0 >= 0 }).sorted()
        guard !ordenadas.isEmpty || !paginasOrdenadas.isEmpty else { return "" }

        var linhas: [String] = []
        if !ordenadas.isEmpty {
            linhas.append("## Notas")
            linhas.append("")
            for a in ordenadas {
                let rotulo = rotuloTipo(a.tipo)
                let texto = a.texto.trimmingCharacters(in: .whitespacesAndNewlines)
                if texto.isEmpty {
                    linhas.append("- **Página \(a.pagina + 1)** (\(rotulo))")
                } else {
                    linhas.append("- **Página \(a.pagina + 1)** (\(rotulo)): \(texto)")
                }
            }
        }
        if !paginasOrdenadas.isEmpty {
            if !linhas.isEmpty { linhas.append("") }
            linhas.append("## Páginas marcadas")
            linhas.append("")
            for p in paginasOrdenadas {
                linhas.append("- Página \(p + 1)")
            }
        }
        return linhas.joined(separator: "\n")
    }

    private static func rotuloTipo(_ tipo: TipoAnotacao) -> String {
        switch tipo {
        case .destaque: return "Destaque"
        case .sublinhado: return "Sublinhado"
        case .nota: return "Nota"
        }
    }
}
