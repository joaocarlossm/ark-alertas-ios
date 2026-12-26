"""Gera o ícone do app (1024x1024, RGB, sem transparência) com Pillow.

Uso: python tools/gerar_icone.py
Saída: ARKAlertas/Assets.xcassets/AppIcon.appiconset/icon-1024.png
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

TAMANHO = 1024
FUNDO = "#07080A"
VERDE = "#3DF07A"
TEXTO = "ARK"
SAIDA = (
    Path(__file__).resolve().parent.parent
    / "ARKAlertas/Assets.xcassets/AppIcon.appiconset/icon-1024.png"
)

FONTES_NEGRITO = [
    "arialbd.ttf",
    "C:/Windows/Fonts/arialbd.ttf",
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "DejaVuSans-Bold.ttf",
]


def carregar_fonte(tamanho: int) -> ImageFont.FreeTypeFont:
    for caminho in FONTES_NEGRITO:
        try:
            return ImageFont.truetype(caminho, tamanho)
        except OSError:
            continue
    return ImageFont.load_default(size=tamanho)


def main() -> None:
    img = Image.new("RGB", (TAMANHO, TAMANHO), FUNDO)
    desenho = ImageDraw.Draw(img)
    fonte = carregar_fonte(380)
    centro = TAMANHO / 2
    desenho.text((centro, centro), TEXTO, fill=VERDE, font=fonte, anchor="mm")
    SAIDA.parent.mkdir(parents=True, exist_ok=True)
    img.save(SAIDA, "PNG")
    print(f"gerado {SAIDA} {img.size} {img.mode}")


if __name__ == "__main__":
    main()
