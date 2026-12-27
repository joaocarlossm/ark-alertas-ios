import ARKCore
import SwiftUI

struct TelaMetricas: View {
    @Environment(Ambiente.self) private var ambiente
    @State private var periodo: Periodo = .mes
    @State private var dia = Datas.diaBrasilia(Date())
    @State private var dados: Metricas?
    @State private var carregando = false
    @State private var falha: String?

    private var codigos: [String] {
        guard let d = dados else { return [] }
        let extras = d.porAlerta.keys.filter { !InfoAlerta.ordem.contains($0) }.sorted()
        return InfoAlerta.ordem.filter { d.porAlerta[$0] != nil } + extras
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                cabecalho
                if let falha {
                    Text(falha).font(.system(size: 13, weight: .medium)).foregroundStyle(Tema.pendente)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let d = dados {
                    if d.total.recebidas == 0 {
                        Text("Sem entradas neste período")
                            .font(.system(size: 14)).foregroundStyle(Tema.secundario)
                            .padding(.top, 40)
                    } else {
                        total(d.total)
                        ForEach(codigos, id: \.self) { c in
                            if let g = d.porAlerta[c] { cartaoAlerta(c, g) }
                        }
                    }
                } else if carregando {
                    ProgressView().tint(Tema.secundario).padding(.top, 40)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .refreshable { await carregar() }
        .task(id: "\(periodo.rawValue)|\(dia)") {
            dados = nil
            falha = nil
            await carregar()
        }
    }

    // MARK: cabeçalho

    private var cabecalho: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Métricas")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(Tema.texto)
                Spacer()
                HStack(spacing: 4) {
                    chip("Dia", .dia)
                    chip("Mês", .mes)
                }
                .padding(4)
                .background(Capsule().fill(Tema.card))
                .overlay(Capsule().stroke(Tema.borda, lineWidth: 1))
            }
            HStack {
                Text(periodo == .dia ? TextoDia.longo(dia) : TextoDia.mes(dia))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tema.secundario)
                Spacer()
                SeletorDia(dia: $dia)
            }
        }
    }

    private func chip(_ titulo: String, _ p: Periodo) -> some View {
        let ativo = periodo == p
        return Button { periodo = p } label: {
            Text(titulo)
                .font(.system(size: 13, weight: .semibold))
                .padding(.horizontal, 16).frame(height: 34)
                .foregroundStyle(ativo ? Color(hex: "#07080A") : Tema.secundario)
                .background(Capsule().fill(ativo ? Tema.texto : Color.clear))
        }
        .buttonStyle(.plain)
    }

    // MARK: card total

    private func total(_ g: Grupo) -> some View {
        let escuro = Color(hex: "#06120A")
        return VStack(spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Lucro das suas entradas").font(.system(size: 13, weight: .semibold))
                    Text(Formato.dinheiro(g.lucro))
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                Spacer()
                Text("ROI " + Self.roi(g.roi))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Tema.green)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Capsule().fill(escuro))
            }
            HStack(spacing: 8) {
                mini("\(g.pegas)", "pegas", escuro)
                mini(Self.pct(g.acertoPegas), "acerto das pegas", escuro)
                mini(Self.pct(g.acerto), "acerto dos alertas", escuro)
            }
        }
        .foregroundStyle(escuro)
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: "#A9A6FF"), Color(hex: "#8683E8")],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
    }

    private func mini(_ valor: String, _ rotulo: String, _ escuro: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(valor).font(.system(size: 18, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
            Text(rotulo).font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(escuro.opacity(0.12)))
    }

    // MARK: card por alerta

    private func cartaoAlerta(_ codigo: String, _ g: Grupo) -> some View {
        let cor = Tema.corAlerta(codigo)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 3).fill(cor).frame(width: 10, height: 10)
                    Text(InfoAlerta.nome(codigo)).font(.system(size: 14, weight: .bold))
                }
                Spacer()
                Text(Self.pct(g.acerto)).font(.system(size: 18, weight: .bold, design: .rounded))
            }
            BarraAcerto(empate: g.oddMedia.map { Formato.acertoEmpate(odd: $0) },
                        metodo: g.acerto, peguei: g.acertoPegas, corMetodo: cor)
            linha("Recebidas", "\(g.recebidas)")
            linha("Greens / reds", "\(g.greens) / \(g.reds)")
            linha("Pegas", "\(g.pegas)")
            linha("Acerto das pegas", Self.pct(g.acertoPegas))
            linha("Odd média", g.oddMedia.map { Formato.odd($0) } ?? "—")
            linha("Lucro", Formato.dinheiro(g.lucro),
                  cor: g.lucro > 0 ? Tema.green : (g.lucro < 0 ? Tema.red : Tema.texto))
            linha("ROI", Self.roi(g.roi))
            linha("Não peguei", "\(g.naoPeguei)")
            linha("Não deu tempo", "\(g.semTempo)")
            linha("A marcar", "\(g.pendentes)")
            linha("A conferir", "\(g.aConferir)")
        }
        .foregroundStyle(Tema.texto)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Tema.card))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Tema.borda, lineWidth: 1))
    }

    private func linha(_ rotulo: String, _ valor: String, cor: Color = Tema.texto) -> some View {
        HStack {
            Text(rotulo).font(.system(size: 12)).foregroundStyle(Tema.secundario)
            Spacer()
            Text(valor).font(.system(size: 13, weight: .semibold)).foregroundStyle(cor)
        }
    }

    // MARK: formatação (nil → "—", nunca "0%")

    static func pct(_ v: Double?) -> String {
        guard let v else { return "—" }
        return String(format: "%.0f", v * 100).appending("%")
    }

    static func roi(_ v: Double?) -> String {
        guard let v else { return "—" }
        let n = String(format: "%.1f", abs(v) * 100).replacingOccurrences(of: ".", with: ",")
        if n == "0,0" { return "0,0%" }
        return (v > 0 ? "+" : "\u{2212}") + n + "%"
    }

    // MARK: dados

    private func carregar() async {
        guard let api = ambiente.api else { return }
        carregando = true
        defer { if !Task.isCancelled { carregando = false } }
        do {
            dados = try await api.metricas(periodo: periodo, data: dia)
            falha = nil
        } catch {
            if error is CancellationError || Task.isCancelled { return }
            if !ambiente.tratar(error) {
                falha = "Sem conexão com o servidor"
            }
        }
    }
}

/// Trilha 0–100% com três marcas: empate (tracejada), método (cor do alerta) e peguei (verde).
/// Valor nil → marca escondida e "—" na legenda.
private struct BarraAcerto: View {
    let empate: Double?
    let metodo: Double?
    let peguei: Double?
    let corMetodo: Color

    private let neutro = Color(hex: "#9BA3AF")
    private let verde = Color(hex: "#3DF07A")

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(hex: "#1E2228")).frame(height: 8)
                    if let empate {
                        Path { p in
                            let x = pos(empate, w)
                            p.move(to: CGPoint(x: x, y: 0))
                            p.addLine(to: CGPoint(x: x, y: 18))
                        }
                        .stroke(neutro, style: StrokeStyle(lineWidth: 2, dash: [3, 2]))
                    }
                    if let metodo {
                        Rectangle().fill(corMetodo).frame(width: 3, height: 18).offset(x: pos(metodo, w) - 1.5)
                    }
                    if let peguei {
                        Rectangle().fill(verde).frame(width: 3, height: 18).offset(x: pos(peguei, w) - 1.5)
                    }
                }
                .frame(height: 18)
            }
            .frame(height: 18)
            HStack(spacing: 12) {
                legenda("Empate", empate, neutro, tracejada: true)
                legenda("Método", metodo, corMetodo, tracejada: false)
                legenda("Peguei", peguei, verde, tracejada: false)
                Spacer(minLength: 0)
            }
        }
    }

    private func pos(_ v: Double, _ w: CGFloat) -> CGFloat { CGFloat(max(0, min(1, v))) * w }

    private func legenda(_ nome: String, _ v: Double?, _ cor: Color, tracejada: Bool) -> some View {
        HStack(spacing: 4) {
            if tracejada {
                Path { p in p.move(to: CGPoint(x: 1, y: 0)); p.addLine(to: CGPoint(x: 1, y: 10)) }
                    .stroke(cor, style: StrokeStyle(lineWidth: 2, dash: [3, 2]))
                    .frame(width: 2, height: 10)
            } else {
                Rectangle().fill(cor).frame(width: 3, height: 10)
            }
            Text("\(nome) \(TelaMetricas.pct(v))")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Tema.secundario)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}
