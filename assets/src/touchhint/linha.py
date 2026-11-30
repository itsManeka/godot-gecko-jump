# -*- coding: utf-8 -*-
"""Tile da linha divisoria do TouchHint (2x8): geometria pura das constantes de TouchHint.gd.

LINHA_LARGURA = 2 (largura), TRACO = 4 (traco opaco, linhas 0-3) + 4 de vazio (linhas 4-7), COR_LINHA = branco com
alfa 0,6 (153). Repetido na vertical, o topo de um tile segue a base do anterior sem emenda (traco 4 + vazio 4).
Uso: python assets/src/touchhint/linha.py
"""
import os

from PIL import Image

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
SAIDA = os.path.join(RAIZ, "assets", "touchhint-linha.png")
LINHA_LARGURA = 2
TRACO = 4
COR_LINHA = (255, 255, 255, 153)  # Color(1, 1, 1, 0.6) -> round(0.6 * 255) = 153


def main():
    tela = Image.new("RGBA", (LINHA_LARGURA, TRACO * 2), (0, 0, 0, 0))
    for y in range(TRACO):
        for x in range(LINHA_LARGURA):
            tela.putpixel((x, y), COR_LINHA)
    os.makedirs(os.path.dirname(SAIDA), exist_ok=True)
    tela.save(SAIDA, format="PNG", optimize=False, compress_level=9)
    print("saida: %s (%dx%d) traco %d + vazio %d, alfa %d" % (SAIDA, tela.size[0], tela.size[1], TRACO, TRACO, COR_LINHA[3]))


if __name__ == "__main__":
    main()
