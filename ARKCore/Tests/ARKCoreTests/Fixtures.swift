import Foundation

enum Fixtures {
    static let entradaCompleta = """
    {"id": "40985", "alerta": "TRIPLEX", "casa": "Genoa", "fora": "Udinese", "campeonato": "Serie A",
     "minuto": 65, "gols_aviso": 0, "placar_aviso": "0-0",
     "enviado_em": "2026-12-26T18:04:12+00:00",
     "placar_final": "2-1", "resultado": "green", "situacao": "peguei",
     "odd": 1.65, "stake": 20.0, "marcado_em": "2026-12-26T18:05:00.123456+00:00",
     "escudo_casa": "https://exemplo.com/genoa.png", "escudo_fora": null}
    """

    static let entradaIncompleta = """
    {"id": "39166-2", "alerta": "OVER", "casa": null, "fora": null, "campeonato": null,
     "minuto": null, "gols_aviso": null, "placar_aviso": null,
     "enviado_em": "2026-12-26T18:04:12+00:00",
     "placar_final": null, "resultado": null, "situacao": null,
     "odd": null, "stake": null, "marcado_em": null,
     "escudo_casa": null, "escudo_fora": null}
    """

    static let saude = """
    {"ok": true, "ultimo_alerta_em": "2026-12-26T18:04:12+00:00",
     "listener_batida": "2026-12-26T18:30:00+00:00",
     "listener_vivo": true, "ark_sessao_valida": false}
    """

    static let grupoZerado = """
    {"recebidas": 0, "greens": 0, "reds": 0, "a_conferir": 0, "sem_resultado": 0,
     "acerto": null, "pegas": 0, "pegas_greens": 0, "acerto_pegas": null, "odd_media": null,
     "lucro": 0.0, "roi": null, "nao_peguei": 0, "sem_tempo": 0, "pendentes": 0}
    """

    static let metricas = """
    {"total": {"recebidas": 10, "greens": 5, "reds": 3, "a_conferir": 1, "sem_resultado": 2,
               "acerto": 0.625, "pegas": 4, "pegas_greens": 3, "acerto_pegas": 0.75, "odd_media": 1.52,
               "lucro": 14.6, "roi": 0.4712, "nao_peguei": 2, "sem_tempo": 1, "pendentes": 3},
     "por_alerta": {"TRIPLEX": \(grupoZerado), "OVER": \(grupoZerado), "ZEBRA": \(grupoZerado)}}
    """

    static let config = """
    {"odd_min": {"TRIPLEX": 1.4, "OVER": 1.4, "ZEBRA": 1.4}, "stake_padrao": 10.0}
    """
}
