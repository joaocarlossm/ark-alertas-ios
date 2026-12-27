import ARKCore
import SwiftUI
import WidgetKit

struct Historico: View {
    @Environment(Ambiente.self) private var ambiente
    /// nil = últimos dias do cache, agrupados por dia.
    @State private var diaEscolhido: String?
    @State private var lista: [Entrada] = []
    @State private var carregando = false

    private var hoje: String { Datas.diaBrasilia(Date()) }

    private struct GrupoDia { let dia: String; let itens: [Entrada] }

    private var grupos: [GrupoDia] {
        let por = Dictionary(grouping: lista) { Datas.diaBrasilia($0.enviadoEm) }
        return por.keys.sorted(by: >).map { GrupoDia(dia: $0, itens: por[$0]!.sorted { $0.enviadoEm > $1.enviadoEm }) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                cabecalho
                if let aviso = ambiente.aviso {
                    Text(aviso)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tema.pendente)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .onTapGesture { ambiente.aviso = nil }
                }
                if lista.isEmpty {
                    Text(carregando ? "Carregando…" : "Nenhuma entrada neste período.")
                        .font(.system(size: 14))
                        .foregroundStyle(Tema.secundario)
                        .padding(.top, 40)
                } else {
                    ForEach(grupos, id: \.dia) { g in
                        VStack(spacing: 10) {
                            Text(TextoDia.longo(g.dia))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Tema.secundario)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 6)
                            ForEach(g.itens) { e in
                                ItemHistorico(entrada: e) { dia in await aoCorrigir(dia: dia) }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .refreshable { await carregar(forcar: true) }
        .task(id: diaEscolhido) { await carregar(forcar: false) }
        .onChange(of: ambiente.entradaAberta) { antiga, nova in
            // Marcar fechou: a lista local pode estar desatualizada.
            if antiga != nil, nova == nil { Task { await carregar(forcar: false) } }
        }
    }

    private var cabecalho: some View {
        HStack {
            Text("Histórico")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(Tema.texto)
            Spacer()
            if diaEscolhido != nil {
                Button { diaEscolhido = nil } label: { ChipPilula(texto: "Recentes") }
                    .buttonStyle(.plain)
            }
            SeletorDia(dia: Binding(
                get: { diaEscolhido ?? hoje },
                set: { diaEscolhido = $0 }
            ))
        }
    }

    private func carregar(forcar: Bool) async {
        guard let repositorio = ambiente.repositorio else { return }
        carregando = true
        defer { carregando = false }
        if let dia = diaEscolhido {
            var itens = await repositorio.entradas(doDia: dia)
            let recente = dia >= Datas.somarDias(hoje, -29)
            if forcar || !recente || itens.isEmpty {
                do {
                    try await repositorio.atualizar(desde: dia, ate: dia)
                    itens = await repositorio.entradas(doDia: dia)
                } catch {
                    if error is CancellationError || Task.isCancelled { return }
                    ambiente.tratar(error)
                }
            }
            // O cache descarta dias muito antigos: nesse caso lê direto do servidor.
            if itens.isEmpty, let api = ambiente.api, dia < Datas.somarDias(hoje, -55) {
                itens = ((try? await api.entradas(desde: dia, ate: dia)) ?? [])
                    .filter { Datas.diaBrasilia($0.enviadoEm) == dia }
            }
            lista = itens
        } else {
            if forcar { await ambiente.atualizarTudo(dias: 30) }
            let corte = Datas.somarDias(hoje, -29)
            lista = await repositorio.entradas().filter { Datas.diaBrasilia($0.enviadoEm) >= corte }
        }
    }

    private func aoCorrigir(dia: String) async {
        guard let repositorio = ambiente.repositorio else { return }
        do { try await repositorio.atualizar(desde: dia, ate: dia) }
        catch {
            if error is CancellationError || Task.isCancelled { return }
            if !ambiente.tratar(error) {
                ambiente.erro = nil
                ambiente.mostrarAviso("Salvo; não deu para atualizar a lista")
            }
        }
        await carregar(forcar: false)
        await ambiente.recarregarEntradas()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// Card + ações de resultado manual.
private struct ItemHistorico: View {
    @Environment(Ambiente.self) private var ambiente
    let entrada: Entrada
    let aoCorrigir: (String) async -> Void

    @State private var digitando = false
    @State private var texto = ""
    @State private var enviando = false
    @State private var erro: String?
    @State private var confirmarLimpar = false

    private var aConferir: Bool { entrada.estadoResultado(agora: Date()) == .aConferir }
    private var podeLimpar: Bool { entrada.resultado != nil || entrada.placarFinal != nil }

    private static let formato = try! NSRegularExpression(pattern: "^\\d{1,2}-\\d{1,2}$")

    private var valido: Bool {
        let t = texto.trimmingCharacters(in: .whitespaces)
        return Self.formato.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil
    }

    var body: some View {
        VStack(spacing: 8) {
            CardEntrada(entrada: entrada)
            if aConferir || podeLimpar { acoes }
        }
        .confirmationDialog("Limpar o resultado desta entrada?", isPresented: $confirmarLimpar,
                            titleVisibility: .visible) {
            Button("Limpar resultado", role: .destructive) { enviar(nil) }
            Button("Cancelar", role: .cancel) {}
        }
    }

    @ViewBuilder private var acoes: some View {
        if digitando {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    TextField("placar final, ex.: 2-1", text: $texto)
                        .keyboardType(.numbersAndPunctuation)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tema.texto)
                        .padding(.horizontal, 14).frame(height: 44)
                        .background(Capsule().fill(Tema.cardAlto))
                    Button { enviar(texto.trimmingCharacters(in: .whitespaces)) } label: {
                        Text("Salvar")
                            .font(.system(size: 13, weight: .bold))
                            .padding(.horizontal, 18).frame(height: 44)
                            .foregroundStyle(Tema.sobreVerde)
                            .background(Capsule().fill(Tema.green.opacity(valido ? 1 : 0.35)))
                    }
                    .buttonStyle(.plain)
                    .disabled(!valido || enviando)
                    Button("Cancelar") { digitando = false; erro = nil }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tema.secundario)
                }
                if let erro {
                    Text(erro).font(.system(size: 12)).foregroundStyle(Tema.red)
                }
            }
        } else {
            HStack(spacing: 8) {
                if aConferir {
                    botao("Lançar placar", destaque: true) { texto = ""; digitando = true }
                }
                if podeLimpar { botao("Limpar resultado") { confirmarLimpar = true } }
            }
            .disabled(enviando)
        }
    }

    private func botao(_ titulo: String, destaque: Bool = false, acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            Text(titulo)
                .font(.system(size: 13, weight: .bold))
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity).frame(height: 40)
                .foregroundStyle(destaque ? Tema.sobreVerde : Tema.texto)
                .background(Capsule().fill(destaque ? Tema.green : Tema.cardAlto))
        }
        .buttonStyle(.plain)
    }

    private func enviar(_ placar: String?) {
        guard let api = ambiente.api else { return }
        enviando = true
        erro = nil
        let dia = Datas.diaBrasilia(entrada.enviadoEm)
        Task {
            defer { enviando = false }
            do {
                _ = try await api.resultado(id: entrada.id, placarFinal: placar)
                digitando = false
                await aoCorrigir(dia)
            } catch ErroAPI.invalido(let msg) {
                erro = msg
            } catch ErroAPI.naoEncontrado {
                erro = "Entrada não encontrada"
            } catch ErroAPI.servidor {
                erro = "Erro no servidor, tente de novo"
            } catch {
                if error is CancellationError || Task.isCancelled { return }
                if !ambiente.tratar(error) { erro = "Sem conexão com o servidor" }
            }
        }
    }
}
