import Foundation

/// Retângulo achado na imagem da página (bordas de caixas e quadrados). Normalizado de 0 a 1, origem em cima à esquerda.
public struct RetanguloDetectado: Equatable, Sendable {
    public let x: Double
    public let y: Double
    public let largura: Double
    public let altura: Double

    public init(x: Double, y: Double, largura: Double, altura: Double) {
        self.x = x
        self.y = y
        self.largura = largura
        self.altura = altura
    }
}

/// Campo de formulário encontrado numa página sem campos. Caixa normalizada, origem em cima à esquerda.
public struct CampoDetectado: Equatable, Sendable {
    public enum Tipo: Equatable, Sendable { case texto, caixaSelecao }

    public let tipo: Tipo
    public let nome: String
    public let x: Double
    public let y: Double
    public let largura: Double
    public let altura: Double

    public init(tipo: Tipo, nome: String, x: Double, y: Double, largura: Double, altura: Double) {
        self.tipo = tipo
        self.nome = nome
        self.x = x
        self.y = y
        self.largura = largura
        self.altura = altura
    }

    var retangulo: RetanguloDetectado { RetanguloDetectado(x: x, y: y, largura: largura, altura: altura) }
}

/// Acha campos de formulário a partir do texto (OCR) e dos retângulos da página, como o "Preparar formulário" do Acrobat.
/// Regras, em ordem de prioridade: sublinhados ("Nome: ____"), rótulo com ":" seguido de espaço vazio,
/// símbolos de caixa (☐, [ ]), quadrados pequenos, retângulos largos sem texto dentro e linhas horizontais.
public enum Formularios {
    /// Onde termina um campo que vai até o fim da linha.
    public static let margemDireita = 0.95
    private static let folga = 0.01
    private static let larguraMinima = 0.08
    private static let simbolosCaixa = ["☐", "□", "❑", "▢", "[ ]", "( )"]

    public static func detectarCampos(
        linhas: [LinhaOCR], retangulos: [RetanguloDetectado], existentes: [RetanguloDetectado] = [],
        larguraPagina: Double, alturaPagina: Double
    ) -> [CampoDetectado] {
        let texto = linhas.filter { OCR.temTexto($0.texto) }
        var achados: [CampoDetectado] = []
        for linha in texto {
            if let campo = campoDeSublinhado(linha, linhas: texto)
                ?? campoDeRotulo(linha, linhas: texto)
                ?? caixaDeSimbolo(linha, larguraPagina: larguraPagina, alturaPagina: alturaPagina) {
                achados.append(campo)
            }
        }
        for retangulo in retangulos where !contemTexto(retangulo, texto) && !ehLetra(retangulo, texto) {
            if let campo = campoDeRetangulo(retangulo, linhas: texto, larguraPagina: larguraPagina, alturaPagina: alturaPagina) {
                achados.append(campo)
            }
        }

        var aceitos: [CampoDetectado] = []
        for campo in achados where !(existentes + aceitos.map(\.retangulo)).contains(where: { sobrepoe($0, campo.retangulo) }) {
            aceitos.append(campo)
        }
        return nomesUnicos(aceitos.sorted { abs($0.y - $1.y) > 0.005 ? $0.y < $1.y : $0.x < $1.x })
    }

    // MARK: Regras

    /// "Nome: ______": o campo ocupa o trecho dos sublinhados, estimado pela posição dos caracteres.
    private static func campoDeSublinhado(_ linha: LinhaOCR, linhas: [LinhaOCR]) -> CampoDetectado? {
        let caracteres = Array(linha.texto)
        guard let inicio = caracteres.firstIndex(of: "_") else { return nil }
        var fim = inicio
        while fim < caracteres.count, caracteres[fim] == "_" { fim += 1 }
        guard fim - inicio >= 3 else { return nil }

        let porCaractere = linha.largura / Double(caracteres.count)
        var nome = rotulo(String(caracteres[..<inicio]))
        if nome.isEmpty { nome = vizinhaAEsquerda(de: linha.x, linha: linha, linhas: linhas).map { rotulo($0.texto) } ?? "" }
        return CampoDetectado(tipo: .texto, nome: nome, x: linha.x + porCaractere * Double(inicio), y: linha.y - linha.altura * 0.15,
                              largura: porCaractere * Double(fim - inicio), altura: linha.altura * 1.3)
    }

    /// "Telefone:" com espaço vazio à direita: o campo vai até o próximo texto da linha ou até a margem.
    private static func campoDeRotulo(_ linha: LinhaOCR, linhas: [LinhaOCR]) -> CampoDetectado? {
        guard linha.texto.trimmingCharacters(in: .whitespaces).hasSuffix(":") else { return nil }
        let inicio = linha.x + linha.largura + folga
        let proxima = linhas.filter { $0 != linha && mesmaLinha($0, linha) && $0.x >= linha.x + linha.largura }.map(\.x).min()
        let fim = (proxima ?? margemDireita + folga) - folga
        guard fim - inicio >= larguraMinima else { return nil }
        return CampoDetectado(tipo: .texto, nome: rotulo(linha.texto), x: inicio, y: linha.y - linha.altura * 0.15,
                              largura: fim - inicio, altura: linha.altura * 1.3)
    }

    /// "☐ Aceito": caixa quadrada no começo da linha, do tamanho da altura do texto.
    private static func caixaDeSimbolo(_ linha: LinhaOCR, larguraPagina: Double, alturaPagina: Double) -> CampoDetectado? {
        let texto = linha.texto.trimmingCharacters(in: .whitespaces)
        guard let simbolo = simbolosCaixa.first(where: { texto.hasPrefix($0) }) else { return nil }
        let lado = linha.altura * alturaPagina
        return CampoDetectado(tipo: .caixaSelecao, nome: rotulo(String(texto.dropFirst(simbolo.count))),
                              x: linha.x, y: linha.y, largura: lado / larguraPagina, altura: linha.altura)
    }

    /// Quadrado pequeno vira caixa de seleção; retângulo largo e baixo vira campo de texto. Medidas em pontos.
    private static func campoDeRetangulo(_ r: RetanguloDetectado, linhas: [LinhaOCR],
                                         larguraPagina: Double, alturaPagina: Double) -> CampoDetectado? {
        let largura = r.largura * larguraPagina, altura = r.altura * alturaPagina
        guard altura > 0 else { return nil }
        let proporcao = largura / altura
        if (6...30).contains(largura), (6...30).contains(altura), (0.75...1.33).contains(proporcao) {
            // O Vision costuma ler o quadrado como "_" ou "-" no começo do texto ao lado; o rótulo tira esses símbolos.
            let nome = linhas.filter { mesmaLinha($0, r) && $0.x >= r.x - folga && $0.x + $0.largura > r.x + r.largura }
                .min { $0.x < $1.x }.map { rotulo($0.texto) } ?? ""
            return CampoDetectado(tipo: .caixaSelecao, nome: nome, x: r.x, y: r.y, largura: r.largura, altura: r.altura)
        }
        if largura >= 60, (12...60).contains(altura), proporcao >= 3 {
            let nome = (vizinhaAEsquerda(de: r.x, linha: r, linhas: linhas) ?? linhaAcima(de: r, linhas: linhas)).map { rotulo($0.texto) } ?? ""
            return CampoDetectado(tipo: .texto, nome: nome, x: r.x, y: r.y, largura: r.largura, altura: r.altura)
        }
        if altura <= 4, largura >= 40, r.largura <= 0.8 { return campoDeLinha(r, linhas: linhas, alturaPagina: alturaPagina) }
        return nil
    }

    /// Linha de assinatura ou sublinhado desenhado: o campo fica logo acima, com o nome do texto à esquerda na mesma altura.
    /// Linha sob um texto que a cobre (título sublinhado) não é campo; linha que atravessa a página é separador.
    private static func campoDeLinha(_ r: RetanguloDetectado, linhas: [LinhaOCR], alturaPagina: Double) -> CampoDetectado? {
        let sublinhaTexto = linhas.contains { linha in
            let cobre = min(linha.x + linha.largura, r.x + r.largura) - max(linha.x, r.x)
            let distancia = (r.y - (linha.y + linha.altura)) * alturaPagina
            return cobre > r.largura / 2 && (-2...6).contains(distancia)
        }
        guard !sublinhaTexto else { return nil }
        let altura = 16 / alturaPagina
        let campo = RetanguloDetectado(x: r.x, y: r.y - altura, largura: r.largura, altura: altura)
        let nome = linhas.filter { mesmaLinha($0, campo) && $0.x < r.x }.max { $0.x < $1.x }.map { rotulo($0.texto) } ?? ""
        return CampoDetectado(tipo: .texto, nome: nome, x: campo.x, y: campo.y, largura: campo.largura, altura: campo.altura)
    }

    // MARK: Apoio

    /// Nome do campo a partir do rótulo: sem sublinhados, sem ":" e sem marcadores ou símbolos de caixa nas pontas.
    static func rotulo(_ texto: String) -> String {
        texto.replacingOccurrences(of: "_", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: ":-–•·☐□❑▢").union(.whitespaces))
    }

    private static func vizinhaAEsquerda(de x: Double, linha: some Caixa, linhas: [LinhaOCR]) -> LinhaOCR? {
        linhas.filter { mesmaLinha($0, linha) && $0.x + $0.largura <= x + folga && $0.x < x }.max { $0.x < $1.x }
    }

    private static func linhaAcima(de r: RetanguloDetectado, linhas: [LinhaOCR]) -> LinhaOCR? {
        linhas.filter { $0.y + $0.altura <= r.y + folga && r.y - ($0.y + $0.altura) < 0.03
            && $0.x < r.x + r.largura && $0.x + $0.largura > r.x }
            .max { $0.y < $1.y }
    }

    /// Contorno de uma letra: fica dentro de uma linha de texto, com folga de um quarto da altura porque o Vision
    /// corta a caixa do texto justa. A exceção é o quadrado no começo de uma linha que não começa por letra ou número,
    /// porque aí o Vision leu a caixa como símbolo ("_ Aceito").
    private static func ehLetra(_ r: RetanguloDetectado, _ linhas: [LinhaOCR]) -> Bool {
        linhas.contains { linha in
            let margem = linha.altura / 4
            let dentro = r.x >= linha.x - margem && r.y >= linha.y - margem
                && r.x + r.largura <= linha.x + linha.largura + margem && r.y + r.altura <= linha.y + linha.altura + margem
            let simbolo = abs(r.x - linha.x) < folga && !(linha.texto.first?.isLetter ?? false || linha.texto.first?.isNumber ?? false)
            return dentro && !simbolo
        }
    }

    private static func contemTexto(_ r: RetanguloDetectado, _ linhas: [LinhaOCR]) -> Bool {
        linhas.contains { linha in
            let cx = linha.x + linha.largura / 2, cy = linha.y + linha.altura / 2
            return cx > r.x && cx < r.x + r.largura && cy > r.y && cy < r.y + r.altura
        }
    }

    /// Mesma linha: as duas caixas se sobrepõem em mais da metade da altura da menor.
    private static func mesmaLinha(_ a: some Caixa, _ b: some Caixa) -> Bool {
        let sobreposicao = min(a.y + a.altura, b.y + b.altura) - max(a.y, b.y)
        let menor = min(a.altura, b.altura)
        return menor > 0 && sobreposicao / menor > 0.5
    }

    /// Dois campos no mesmo lugar: a interseção cobre mais da metade do menor.
    private static func sobrepoe(_ a: RetanguloDetectado, _ b: RetanguloDetectado) -> Bool {
        let largura = min(a.x + a.largura, b.x + b.largura) - max(a.x, b.x)
        let altura = min(a.y + a.altura, b.y + b.altura) - max(a.y, b.y)
        guard largura > 0, altura > 0 else { return false }
        let menor = min(a.largura * a.altura, b.largura * b.altura)
        return menor > 0 && largura * altura / menor > 0.5
    }

    /// Nomes vazios viram "Campo"; repetidos ganham número ("Nome", "Nome 2").
    private static func nomesUnicos(_ campos: [CampoDetectado]) -> [CampoDetectado] {
        var vistos: [String: Int] = [:]
        return campos.map { campo in
            let base = campo.nome.isEmpty ? "Campo" : campo.nome
            let n = (vistos[base] ?? 0) + 1
            vistos[base] = n
            return CampoDetectado(tipo: campo.tipo, nome: n == 1 ? base : "\(base) \(n)",
                                  x: campo.x, y: campo.y, largura: campo.largura, altura: campo.altura)
        }
    }
}

/// Qualquer caixa normalizada: linha de texto ou retângulo.
protocol Caixa {
    var x: Double { get }
    var y: Double { get }
    var largura: Double { get }
    var altura: Double { get }
}

extension LinhaOCR: Caixa {}
extension RetanguloDetectado: Caixa {}
