# -*- coding: utf-8 -*-
"""Ilustracao do modo Puro (128x128): composicao deterministica de sprites aprovados.

Gecko verde (idle) em (32,22) sobre plataforma-verde em (16,84); pocao powerup-camaleao 1x em (88,10)
barrada por um glifo X m5x7 vermelho #ec4848 com contorno preto de 1 px (power-up barrado = sem power-ups).
Caminhos relativos a raiz do repo (derivados deste arquivo). Sem aleatoriedade; NEAREST; escala 1x.
Uso: python assets/src/modos/puro.py
"""
import os

from PIL import Image, ImageDraw, ImageFont

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
SAIDA = os.path.join(RAIZ, "assets", "modos", "puro.png")
VERMELHO = (0xEC, 0x48, 0x48, 255)
PRETO = (0, 0, 0, 255)


def abrir(rel):
    return Image.open(os.path.join(RAIZ, *rel.split("/"))).convert("RGBA")


def topo_superficie(im):
    """Primeira linha (y) em que >= 50% da largura e opaca (alfa >= 128): superficie da plataforma,
    ignorando brotinhos e pontas soltas acima dela."""
    a = im.getchannel("A")
    larg, alt = im.size
    for y in range(alt):
        if sum(1 for x in range(larg) if a.getpixel((x, y)) >= 128) * 2 >= larg:
            return y
    raise ValueError("plataforma sem superficie")


def base_opaca(im):
    """Ultima linha (y) com pixel opaco (alfa >= 128)."""
    a = im.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    return a.getbbox()[3] - 1


def glifo_x(tamanho=16):
    """Mascara L (1 bit, sem antialiasing) do 'X' m5x7, recortada na caixa do glifo."""
    fonte = ImageFont.truetype(os.path.join(RAIZ, "fonts", "m5x7.ttf"), tamanho)
    im = Image.new("L", (32, 32), 0)
    d = ImageDraw.Draw(im)
    d.fontmode = "1"
    d.text((8, 8), "X", font=fonte, fill=255)
    im = im.point(lambda v: 255 if v >= 128 else 0)
    return im.crop(im.getbbox())


def main():
    tela = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    plat = abrir("assets/plataforma-verde.png")
    gecko = abrir("assets/src/_orig/gecko-verde.png").crop((0, 0, 64, 64))  # idle, quadro 0 (original versionado)
    # pes encostam na superficie: ultima linha opaca do gecko fica logo acima da linha da superficie
    gy = 84 + topo_superficie(plat) - (base_opaca(gecko) + 1)
    tela.alpha_composite(plat, (16, 84))
    tela.alpha_composite(gecko, (32, gy))
    tela.alpha_composite(abrir("assets/powerup-camaleao.png"), (88, 10))

    m = glifo_x()
    m = m.resize((m.size[0] * 2, m.size[1] * 2), Image.NEAREST)  # X ampliado 2x (aprovado no gate)
    w, h = m.size
    gx, gy = 88 + (32 - w) // 2, 10 + (32 - h) // 2
    borda = Image.new("L", (w + 2, h + 2), 0)
    for dy in (0, 1, 2):
        for dx in (0, 1, 2):
            borda.paste(255, (dx, dy), m)
    camada = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    camada.paste(Image.new("RGBA", borda.size, PRETO), (gx - 1, gy - 1), borda)
    camada.paste(Image.new("RGBA", m.size, VERMELHO), (gx, gy), m)
    tela.alpha_composite(camada)

    os.makedirs(os.path.dirname(SAIDA), exist_ok=True)
    tela.save(SAIDA, format="PNG", optimize=False, compress_level=9)
    print("saida: %s (%dx%d) glifo X %dx%d em (%d,%d)" % (SAIDA, 128, 128, w, h, gx, gy))


if __name__ == "__main__":
    main()
