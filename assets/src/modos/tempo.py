# -*- coding: utf-8 -*-
"""Ilustracao do modo Contra o tempo (128x128 RGBA), composicao deterministica de sprites aprovados.

Gecko vermelho (idle, 64x64) em (6,22) sobre plataforma-vermelho (96x40) em (0,84) e o relogio alado
powerup-desacelera (32x32) em 2x NEAREST em (60,8). Sem aleatoriedade, sem pixel pintado a mao.
Uso: python tempo.py   (caminhos relativos a raiz do repo, derivada da pasta do script)
"""
import os

from PIL import Image

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
ASSETS = os.path.join(RAIZ, "assets")
SAIDA = os.path.join(ASSETS, "modos", "tempo.png")


def abrir(nome):
    return Image.open(os.path.join(ASSETS, nome)).convert("RGBA")


def colar(base, img, pos):
    base.alpha_composite(img, pos)


def linha_baixa(img):
    """Ultima linha com algum pixel opaco (alfa >= 128): o pe mais baixo."""
    for y in range(img.height - 1, -1, -1):
        if any(img.getpixel((x, y))[3] >= 128 for x in range(img.width)):
            return y
    raise SystemExit("imagem vazia")


def linha_superficie(img):
    """Primeira linha com pelo menos metade da largura opaca (grama/corpo); ignora brotinhos soltos acima."""
    for y in range(img.height):
        if sum(1 for x in range(img.width) if img.getpixel((x, y))[3] >= 128) * 2 >= img.width:
            return y
    raise SystemExit("plataforma sem superficie")


def main():
    tela = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    plataforma = abrir("plataforma-vermelho.png")
    gecko = abrir("src/_orig/gecko-vermelho.png").crop((0, 0, 64, 64))  # idle, quadro 0 (original versionado)
    relogio = abrir("powerup-desacelera.png")
    relogio = relogio.resize((relogio.width * 2, relogio.height * 2), Image.NEAREST)
    plat_y = 84
    gecko_y = plat_y + linha_superficie(plataforma) - 1 - linha_baixa(gecko)  # pe mais baixo encosta na superficie
    colar(tela, plataforma, (0, plat_y))
    colar(tela, gecko, (6, gecko_y))
    colar(tela, relogio, (60, 8))
    os.makedirs(os.path.dirname(SAIDA), exist_ok=True)
    tela.save(SAIDA, format="PNG", optimize=False, compress_level=9)
    print("saida: %s %dx%d" % (SAIDA, tela.width, tela.height))


if __name__ == "__main__":
    main()
