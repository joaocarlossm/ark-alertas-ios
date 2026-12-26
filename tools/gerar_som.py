"""Gera o som do alerta (ark.wav) só com a biblioteca padrão.

0,8 s, 44,1 kHz, mono, 16 bits: dois bipes (880 Hz e 1320 Hz) com envelope.
Uso: python tools/gerar_som.py
Saída: ARKAlertas/Recursos/ark.wav (o workflow converte para ark.caf).
"""
import math
import struct
import wave
from pathlib import Path

TAXA = 44100
DURACAO = 0.8
AMPLITUDE = 0.6
ATAQUE = 0.01
SAIDA = Path(__file__).resolve().parent.parent / "ARKAlertas/Recursos/ark.wav"

# (início em s, duração em s, frequência em Hz)
BIPES = [
    (0.00, 0.30, 880.0),
    (0.40, 0.38, 1320.0),
]


def envelope(t: float, duracao: float) -> float:
    """Ataque linear curto e decaimento exponencial até zero no fim do bipe."""
    if t < 0 or t >= duracao:
        return 0.0
    ataque = min(1.0, t / ATAQUE)
    decaimento = math.exp(-4.0 * t / duracao) * (1.0 - t / duracao)
    return ataque * decaimento


def main() -> None:
    total = int(round(TAXA * DURACAO))
    amostras = bytearray()
    for n in range(total):
        t = n / TAXA
        valor = 0.0
        for inicio, duracao, freq in BIPES:
            local = t - inicio
            valor += envelope(local, duracao) * math.sin(2 * math.pi * freq * local)
        valor = max(-1.0, min(1.0, valor * AMPLITUDE))
        amostras += struct.pack("<h", int(valor * 32767))
    SAIDA.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(SAIDA), "wb") as arq:
        arq.setnchannels(1)
        arq.setsampwidth(2)
        arq.setframerate(TAXA)
        arq.writeframes(bytes(amostras))
    print(f"gerado {SAIDA} {total} amostras ({total / TAXA:.3f} s)")


if __name__ == "__main__":
    main()
