import ARKCore
import SwiftUI

struct TelaToken: View {
    @Environment(Ambiente.self) private var ambiente
    @State private var texto = ""
    @State private var conectando = false

    private let fundo = Color(red: 0x07 / 255, green: 0x08 / 255, blue: 0x0A / 255)
    private let card = Color(red: 0x12 / 255, green: 0x15 / 255, blue: 0x1A / 255)
    private let borda = Color(red: 0x23 / 255, green: 0x27 / 255, blue: 0x2E / 255)
    private let verde = Color(red: 0x3D / 255, green: 0xF0 / 255, blue: 0x7A / 255)
    private let vermelho = Color(red: 0xFF / 255, green: 0x6B / 255, blue: 0x70 / 255)
    private let secundario = Color(red: 0x9B / 255, green: 0xA3 / 255, blue: 0xAF / 255)

    var body: some View {
        ZStack {
            fundo.ignoresSafeArea()
            VStack(spacing: 20) {
                Text("ARK Alertas")
                    .font(.largeTitle.bold())
                    .foregroundStyle(verde)
                Text("Cole o token de acesso para conectar ao servidor.")
                    .font(.subheadline)
                    .foregroundStyle(secundario)
                    .multilineTextAlignment(.center)

                SecureField("Token", text: $texto)
                    .textContentType(.password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(16)
                    .background(card, in: RoundedRectangle(cornerRadius: 24))
                    .overlay(RoundedRectangle(cornerRadius: 24).stroke(borda))
                    .foregroundStyle(.white)

                Button {
                    conectar()
                } label: {
                    Text(conectando ? "Conectando…" : "Conectar")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(verde, in: RoundedRectangle(cornerRadius: 24))
                        .foregroundStyle(.black)
                }
                .disabled(conectando || texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(conectando ? 0.6 : 1)

                if let erro = ambiente.erro, !conectando {
                    Text(erro)
                        .font(.footnote)
                        .foregroundStyle(vermelho)
                        .multilineTextAlignment(.center)
                }

                Text(Constantes.base.absoluteString)
                    .font(.caption2)
                    .foregroundStyle(secundario)
            }
            .padding(24)
        }
    }

    private func conectar() {
        conectando = true
        Task {
            let ok = await ambiente.salvarToken(texto)
            conectando = false
            if ok { texto = "" }
        }
    }
}
