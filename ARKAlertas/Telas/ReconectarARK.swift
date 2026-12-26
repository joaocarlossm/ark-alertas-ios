import ARKCore
import SwiftUI
import WebKit

/// Dono do WKWebView. Armazenamento NÃO persistente: nada do site fica no aparelho depois de fechar.
@MainActor
final class NavegadorARK {
    static let dominio = "arkbancada.com.br"
    let webView: WKWebView

    init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = UIColor(Tema.fundo)
        webView.scrollView.backgroundColor = UIColor(Tema.fundo)
    }

    func abrir() {
        // Único contato com o site: a página inicial, aberta pelo usuário.
        webView.load(URLRequest(url: URL(string: "https://\(Self.dominio)/")!))
    }

    /// Só cookies do domínio do ARKbancada (com fronteira de ponto). Nunca logar o resultado.
    func cookies() async -> [(nome: String, valor: String)] {
        let todos: [HTTPCookie] = await withCheckedContinuation { cont in
            webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { cont.resume(returning: $0) }
        }
        return todos.compactMap { c in
            let d = c.domain.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
            guard d == Self.dominio || d.hasSuffix("." + Self.dominio) else { return nil }
            return (nome: c.name, valor: c.value)
        }
    }

    /// Apaga tudo o que o site gravou (cookies, cache, storage).
    func limpar() async {
        webView.stopLoading()
        let loja = webView.configuration.websiteDataStore
        await loja.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
    }
}

struct WebViewARK: UIViewRepresentable {
    let navegador: NavegadorARK

    func makeUIView(context: Context) -> WKWebView {
        navegador.abrir()
        return navegador.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct ReconectarARK: View {
    @Environment(Ambiente.self) private var ambiente
    @Environment(\.dismiss) private var fechar
    @State private var navegador = NavegadorARK()
    @State private var mensagem: String?
    @State private var erro = false
    @State private var enviando = false
    @State private var concluido = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Reconectar ARKbancada")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(Tema.texto)
                Spacer()
                Button("Cancelar") { fechar() }
                    .foregroundStyle(Tema.secundario)
            }
            .padding(.horizontal, 20).padding(.vertical, 14)

            Text("Faça o login no site abaixo. Quando terminar, toque em “Concluí o login”. O app não vê nem guarda a sua senha.")
                .font(.system(size: 13))
                .foregroundStyle(Tema.secundario)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.bottom, 10)

            WebViewARK(navegador: navegador)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.horizontal, 12)

            VStack(spacing: 8) {
                if let mensagem {
                    Text(mensagem)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(erro ? Tema.red : Tema.green)
                        .multilineTextAlignment(.center)
                }
                Button { Task { await concluir() } } label: {
                    Text(enviando ? "Enviando…" : "Concluí o login")
                        .font(.system(size: 16, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Capsule().fill(Tema.green))
                        .foregroundStyle(Tema.sobreVerde)
                }
                .disabled(enviando || concluido)
                .opacity(enviando || concluido ? 0.6 : 1)
            }
            .padding(.horizontal, 20).padding(.vertical, 14)
        }
        .background(Tema.fundo.ignoresSafeArea())
        .onDisappear { Task { await navegador.limpar() } }
    }

    private func concluir() async {
        guard let api = ambiente.api else { return }
        enviando = true
        mensagem = nil
        defer { enviando = false }
        guard let cookie = CookieARK.montar(await navegador.cookies()) else {
            erro = true
            mensagem = "Faça o login antes de concluir"
            return
        }
        do {
            try await api.enviarSessaoARK(cookie: cookie)
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled { return }
            if ambiente.tratar(error) { fechar(); return }
            erro = true
            if case ErroAPI.invalido = error { mensagem = "Sessão recusada pelo servidor" }
            else { mensagem = "Não foi possível enviar a sessão" }
            return
        }
        erro = false
        concluido = true
        mensagem = "Sessão enviada"
        await navegador.limpar()
        ambiente.mostrarAviso("Sessão enviada")
        Task { await ambiente.atualizarTudo() }
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        fechar()
    }
}
