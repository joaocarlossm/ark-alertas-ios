import ARKCore
import SwiftUI

/// Escudo em círculo; sem URL (ou falha ao carregar) mostra as iniciais na cor do alerta.
struct Escudo: View {
    let url: URL?
    let nome: String?
    let cor: Color
    var tamanho: CGFloat = 52

    var body: some View {
        ZStack {
            Circle().fill(Tema.cardAlto)
            if let url {
                AsyncImage(url: url) { fase in
                    switch fase {
                    case .success(let imagem): imagem.resizable().scaledToFit().padding(tamanho * 0.14)
                    default: iniciais
                    }
                }
            } else {
                iniciais
            }
        }
        .frame(width: tamanho, height: tamanho)
        .clipShape(Circle())
        .overlay(Circle().stroke(Tema.borda, lineWidth: 1))
    }

    private var iniciais: some View {
        Text(Formato.iniciais(nome))
            .font(.system(size: tamanho * 0.28, weight: .bold, design: .rounded))
            .foregroundStyle(cor)
    }
}

struct ChipPilula: View {
    let texto: String
    var cor: Color = Tema.secundario
    var preenchido = false

    var body: some View {
        Text(texto)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(preenchido ? Tema.sobreVerde : cor)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(Capsule().fill(preenchido ? cor : cor.opacity(0.14)))
    }
}

struct SeloAlerta: View {
    let codigo: String

    var body: some View {
        let cor = Tema.corAlerta(codigo)
        Text(InfoAlerta.nome(codigo).uppercased())
            .font(.system(size: 11, weight: .bold))
            .tracking(0.5)
            .foregroundStyle(cor)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(cor.opacity(0.16)))
    }
}

enum AbaApp: String, CaseIterable, Identifiable {
    case hoje = "Hoje", metricas = "Métricas", historico = "Histórico", ajustes = "Ajustes"
    var id: String { rawValue }
    var icone: String {
        switch self {
        case .hoje: return "bolt.fill"
        case .metricas: return "chart.bar.fill"
        case .historico: return "clock.fill"
        case .ajustes: return "gearshape.fill"
        }
    }
}

struct BarraAbasFlutuante: View {
    @Binding var selecao: AbaApp

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AbaApp.allCases) { aba in
                let ativa = aba == selecao
                Button { selecao = aba } label: {
                    HStack(spacing: 6) {
                        Image(systemName: aba.icone)
                        if ativa { Text(aba.rawValue).lineLimit(1) }
                    }
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(ativa ? Tema.sobreVerde : Tema.secundario)
                    .padding(.horizontal, ativa ? 16 : 14)
                    .frame(height: 48)
                    .background(Capsule().fill(ativa ? Tema.green : Color.clear))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(aba.rawValue)
            }
        }
        .padding(8)
        .background(Capsule().fill(Color(hex: "#16191F").opacity(0.94)))
        .overlay(Capsule().stroke(Color(hex: "#262B33"), lineWidth: 1))
        .shadow(color: .black.opacity(0.5), radius: 14, y: 8)
    }
}
