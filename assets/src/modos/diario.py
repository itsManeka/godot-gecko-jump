# -*- coding: utf-8 -*-
"""Ilustracao do modo Diario (128x128 RGBA). Composicao deterministica de sprites aprovados.

Gecko amarelo (idle, Rect2(0,0,64,64)) em x=6 e y calculado pelo alfa (pes encostados no topo) sobre
plataforma-amarelo em (0,84); icone-trofeu 24x24 ampliado 2x NEAREST (48x48) em (74,8); glifo '1' m5x7
(tamanho 16, ampliado 2x NEAREST, branco, contorno preto 1 px aplicado depois da ampliacao) abaixo do trofeu.
Sem aleatoriedade, sem pixel pintado. Uso: python assets/src/modos/diario.py
Caminhos derivados deste arquivo (fica em assets/src/modos/).
"""
import os

from PIL import Image, ImageDraw, ImageFont

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
ASSETS = os.path.join(RAIZ, "assets")
SAIDA = os.path.join(ASSETS, "modos", "diario.png")
BRANCO = (255, 255, 255, 255)
PRETO = (0, 0, 0, 255)


def abrir(rel):
    return Image.open(os.path.join(ASSETS, *rel.split("/"))).convert("RGBA")


def linhas_opacas(im):
    """Contagem de pixels com alfa >= 128 por linha."""
    larg, alt = im.size
    px = im.load()
    return [sum(1 for x in range(larg) if px[x, y][3] >= 128) for y in range(alt)]


def topo_superficie(plataforma):
    """Primeira linha da plataforma com >= 50% da largura opaca (ignora os brotinhos soltos acima)."""
    for y, n in enumerate(linhas_opacas(plataforma)):
        if n * 2 >= plataforma.size[0]:
            return y
    raise ValueError("plataforma sem superficie")


def base_dos_pes(gecko):
    """Ultima linha opaca do recorte do gecko."""
    return max(y for y, n in enumerate(linhas_opacas(gecko)) if n > 0)


def glifo(texto, tamanho=16):
    """Mascara L (1 bit, sem antialiasing) do glifo m5x7, recortada na caixa."""
    fonte = ImageFont.truetype(os.path.join(RAIZ, "fonts", "m5x7.ttf"), tamanho)
    im = Image.new("L", (32, 32), 0)
    d = ImageDraw.Draw(im)
    d.fontmode = "1"
    d.text((8, 8), texto, font=fonte, fill=255)
    im = im.point(lambda v: 255 if v >= 128 else 0)
    return im.crop(im.getbbox())


def main():
    tela = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    plataforma = abrir("plataforma-amarelo.png")
    gecko = abrir("gecko-amarelo.png").crop((0, 0, 64, 64))
    trofeu = abrir("ui/icone-trofeu.png")
    assert plataforma.size == (96, 40) and trofeu.size == (24, 24)
    plat_y = 84
    gecko_y = plat_y + topo_superficie(plataforma) - 1 - base_dos_pes(gecko)
    tela.alpha_composite(plataforma, (0, plat_y))
    tela.alpha_composite(gecko, (6, gecko_y))
    tela.alpha_composite(trofeu.resize((48, 48), Image.NEAREST), (74, 8))

    m = glifo("1")
    m = m.resize((m.size[0] * 2, m.size[1] * 2), Image.NEAREST)
    w, h = m.size
    gx, gy = 74 + (48 - w) // 2, 62  # centrado sob o trofeu (74..121, 8..55), sem cobri-lo
    borda = Image.new("L", (w + 2, h + 2), 0)
    for dy in (0, 1, 2):
        for dx in (0, 1, 2):
            borda.paste(255, (dx, dy), m)
    camada = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    camada.paste(Image.new("RGBA", borda.size, PRETO), (gx - 1, gy - 1), borda)
    camada.paste(Image.new("RGBA", m.size, BRANCO), (gx, gy), m)
    tela.alpha_composite(camada)

    os.makedirs(os.path.dirname(SAIDA), exist_ok=True)
    tela.save(SAIDA, format="PNG", optimize=False, compress_level=9)
    print("saida: %s 128x128 gecko_y=%d glifo %dx%d em (%d,%d)" % (SAIDA, gecko_y, w, h, gx, gy))


if __name__ == "__main__":
    main()
