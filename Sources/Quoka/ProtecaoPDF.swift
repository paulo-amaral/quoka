import AppKit
import PDFKit
import QuokaCore

/// Senha, permissões, remoção de senha e achatamento.
/// Senhas entram só como argumento: não são gravadas, não vão para UserDefaults nem para logs.
@MainActor
enum ProtecaoPDF {
    enum Abertura {
        case aberto(PDFDocument)
        case cancelado
        case falhou
    }

    /// Abre o PDF. Se pedir senha, pergunta até 3 vezes.
    static func abrir(_ url: URL) -> Abertura {
        guard let doc = PDFDocument(url: url) else { return .falhou }
        guard doc.isLocked else { return .aberto(doc) }
        for tentativa in 1...3 {
            let mensagem = tentativa == 1
                ? "Este PDF pede senha para abrir."
                : "Senha incorreta. Tente de novo (\(tentativa) de 3)."
            guard let senha = pedirSenha(titulo: "Abrir \"\(url.lastPathComponent)\"", mensagem: mensagem) else {
                return .cancelado
            }
            if doc.unlock(withPassword: senha) { return .aberto(doc) }
        }
        return .falhou
    }

    /// Grava uma cópia protegida. Senha de abrir é opcional; senha de dono é obrigatória para aplicar permissões.
    static func gravarProtegido(_ doc: PDFDocument, em destino: URL, senhaAbrir: String?, senhaDono: String, permissoes: Permissoes) -> Bool {
        var opcoes: [PDFDocumentWriteOption: Any] = [
            PDFDocumentWriteOption.ownerPasswordOption: senhaDono,
            PDFDocumentWriteOption.accessPermissionsOption: NSNumber(value: UInt(permissoes.bits))
        ]
        if let senhaAbrir, !senhaAbrir.isEmpty {
            opcoes[PDFDocumentWriteOption.userPasswordOption] = senhaAbrir
        }
        return doc.write(to: destino, withOptions: opcoes)
    }

    /// Remove a senha copiando as páginas para um documento novo. Gravar o original sem opções manteria a criptografia.
    /// Limite: o contorno do PDF (sumário) e dados globais do arquivo não são copiados.
    static func gravarSemSenha(_ doc: PDFDocument, em destino: URL) -> Bool {
        let novo = PDFDocument()
        for indice in 0..<doc.pageCount {
            guard let copia = doc.page(at: indice)?.copy() as? PDFPage else { return false }
            novo.insert(copia, at: novo.pageCount)
        }
        return novo.write(to: destino)
    }

    /// Grava com anotações e campos preenchidos transformados em conteúdo fixo.
    static func achatar(_ doc: PDFDocument, em destino: URL) -> Bool {
        doc.write(to: destino, withOptions: [PDFDocumentWriteOption.burnInAnnotationsOption: true])
    }

    private static func pedirSenha(titulo: String, mensagem: String) -> String? {
        let alerta = NSAlert()
        alerta.messageText = titulo
        alerta.informativeText = mensagem
        alerta.addButton(withTitle: "Abrir")
        alerta.addButton(withTitle: "Cancelar")
        let campo = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        alerta.accessoryView = campo
        alerta.window.initialFirstResponder = campo
        guard alerta.runModal() == .alertFirstButtonReturn else { return nil }
        return campo.stringValue
    }
}
