# -*- coding: utf-8 -*-
"""Seta do TouchHint (48x48): glifo '<' da m5x7, branco com contorno preto de 1 px logico, ampliado 4x.

Grade logica 12x12: o glifo '<' (m5x7 tamanho 16, sem antialiasing) fica centrado, preenchido de branco (COR do
TouchHint.gd) e dilatado 1 px logico de preto (COR_CONTORNO); a grade sai ampliada 4x Nearest = 48x48 (slot
TouchHint.SETA). A seta direita e a mesma imagem com flip_h. Sem aleatoriedade.
Uso: python assets/src/touchhint/seta.py
"""
import os

from PIL import Image, ImageDraw, ImageFont

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
SAIDA = os.path.join(RAIZ, "assets", "touchhint-seta.png")
GRADE = 12
ESCALA = 4
BRANCO = (255, 255, 255, 255)
PRETO = (0, 0, 0, 255)


def glifo(caractere="<", tamanho=16):
    """Mascara L (1 bit) do glifo m5x7, recortada na caixa do glifo."""
    fonte = ImageFont.truetype(os.path.join(RAIZ, "fonts", "m5x7.ttf"), tamanho)
    im = Image.new("L", (32, 32), 0)
    d = ImageDraw.Draw(im)
    d.fontmode = "1"
    d.text((8, 8), caractere, font=fonte, fill=255)
    im = im.point(lambda v: 255 if v >= 128 else 0)
    return im.crop(im.getbbox())


def main():
    m = glifo()
    w, h = m.size
    gx, gy = (GRADE - w) // 2, (GRADE - h) // 2
    borda = Image.new("L", (w + 2, h + 2), 0)
    for dy in (0, 1, 2):
        for dx in (0, 1, 2):
            borda.paste(255, (dx, dy), m)
    tela = Image.new("RGBA", (GRADE, GRADE), (0, 0, 0, 0))
    tela.paste(Image.new("RGBA", borda.size, PRETO), (gx - 1, gy - 1), borda)
    tela.paste(Image.new("RGBA", m.size, BRANCO), (gx, gy), m)
    tela = tela.resize((GRADE * ESCALA, GRADE * ESCALA), Image.NEAREST)
    os.makedirs(os.path.dirname(SAIDA), exist_ok=True)
    tela.save(SAIDA, format="PNG", optimize=False, compress_level=9)
    print("saida: %s (%dx%d) glifo < %dx%d em (%d,%d) logico" % (SAIDA, tela.size[0], tela.size[1], w, h, gx, gy))


if __name__ == "__main__":
    main()
