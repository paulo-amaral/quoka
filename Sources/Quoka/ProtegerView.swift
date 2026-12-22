import SwiftUI
import QuokaCore

/// Folha para proteger o PDF com senha de abrir (opcional), senha de dono e permissões.
struct ProtegerView: View {
    @EnvironmentObject var modelo: DocumentModel
    @State private var senhaAbrir = ""
    @State private var confirmarAbrir = ""
    @State private var senhaDono = ""
    @State private var confirmarDono = ""
    @State private var imprimir = true
    @State private var copiarTexto = true
    @State private var editar = false
    @State private var erro: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Proteger com senha").font(.headline)
            Text("Salva uma cópia nova. O arquivo original não muda.")
                .foregroundStyle(.secondary)

            GroupBox("Senha para abrir (opcional)") {
                VStack(spacing: 8) {
                    SecureField("Senha para abrir", text: $senhaAbrir)
                    SecureField("Confirmar senha para abrir", text: $confirmarAbrir)
                }
                .padding(4)
            }

            GroupBox("Senha de permissões (dono do PDF)") {
                VStack(spacing: 8) {
                    SecureField("Senha de permissões", text: $senhaDono)
                    SecureField("Confirmar senha de permissões", text: $confirmarDono)
                }
                .padding(4)
            }

            GroupBox("Permissões de quem abrir sem a senha de dono") {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle("Permitir imprimir", isOn: $imprimir)
                    Toggle("Permitir copiar texto", isOn: $copiarTexto)
                    Toggle("Permitir editar e preencher formulários", isOn: $editar)
                }
                .padding(4)
            }

            if let erro {
                Text(erro).foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Cancelar") { modelo.protegendo = false }
                    .keyboardShortcut(.cancelAction)
                Button("Escolher arquivo e proteger…") { proteger() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 480)
    }

    private func proteger() {
        if !senhaAbrir.isEmpty || !confirmarAbrir.isEmpty {
            if let e = RegrasSenha.validar(senha: senhaAbrir, confirmacao: confirmarAbrir) {
                erro = "Senha para abrir: \(e.mensagem)"
                return
            }
        }
        if let e = RegrasSenha.validar(senha: senhaDono, confirmacao: confirmarDono) {
            erro = "Senha de permissões: \(e.mensagem)"
            return
        }
        let permissoes = Permissoes(imprimir: imprimir, copiarTexto: copiarTexto, editar: editar)
        modelo.protegerPDF(senhaAbrir: senhaAbrir, senhaDono: senhaDono, permissoes: permissoes)
    }
}
