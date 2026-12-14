# -*- coding: utf-8 -*-
"""Ilustracao do modo Zen (128x128 RGBA). Composicao deterministica de sprites aprovados.

Gecko azul no quadro da piscada (Rect2(192,0,64,64), sem pressa) em x=32 e y calculado pelo alfa
(pes encostados no topo da superficie) sobre plataforma-azul em (16,84) e powerup-segunda-chance (coracao) 1x em (88,10).
Sem aleatoriedade, sem escala, sem pixel pintado: so paste de PNGs aprovados. Uso: python zen.py
Caminhos relativos a raiz do repo (este arquivo fica em assets/src/modos/).
"""
import os

from PIL import Image

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
ASSETS = os.path.join(RAIZ, "assets")
SAIDA = os.path.join(ASSETS, "modos", "zen.png")


def abrir(nome):
    return Image.open(os.path.join(ASSETS, nome)).convert("RGBA")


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


def main():
    tela = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    plataforma = abrir("plataforma-azul.png")
    gecko = abrir("src/_orig/gecko-azul.png").crop((192, 0, 256, 64))  # quadro da piscada (4o da 1a linha, original versionado)
    coracao = abrir("powerup-segunda-chance.png")
    assert plataforma.size == (96, 40) and coracao.size == (32, 32)
    plat_y = 84
    # base calculada no proprio recorte de olhos fechados (pode diferir do idle)
    gecko_y = plat_y + topo_superficie(plataforma) - 1 - base_dos_pes(gecko)
    tela.alpha_composite(plataforma, (16, plat_y))
    tela.alpha_composite(gecko, (32, gecko_y))
    tela.alpha_composite(coracao, (88, 10))
    os.makedirs(os.path.dirname(SAIDA), exist_ok=True)
    tela.save(SAIDA, format="PNG", optimize=False, compress_level=9)
    print("saida: %s %dx%d gecko_y=%d" % (SAIDA, tela.size[0], tela.size[1], gecko_y))


if __name__ == "__main__":
    main()
