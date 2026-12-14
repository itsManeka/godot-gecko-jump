# -*- coding: utf-8 -*-
"""Gera assets/nevoa.png a partir das nuvens do e1 aprovado (f619 T4).

Derivado de nevoa_ref.py (ref E aprovada pelo dono em 2026-11-29): 1 faixa, branca lisa, 24 px, silhueta de
topo tirada de assets/fundo/e1-c1.png. Textura opaca (alfa 0/255); a transparencia vem do modulate na cena.
Largura 360 = periodo do loop; a silhueta e escrita com modulo em x, entao a coluna 0 continua a ultima.
Deterministico: sem aleatoriedade; mesma saida byte a byte.

  python nevoa_gen.py [<dir_fundo>] [<saida.png>]
"""
import os
import sys
from collections import deque

import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.dirname(AQUI)
FUNDO = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ASSETS, "fundo")
SAIDA = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ASSETS, "nevoa.png")
W = 360
ALT = 24
BRANCO = (255, 253, 245)  # branco_texto de palette.gpl

src = np.array(Image.open(os.path.join(FUNDO, "e1-c1.png")).convert("RGBA"))
alfa = src[..., 3] > 0
vis = np.zeros_like(alfa)
perfis = []
for y0 in range(src.shape[0]):
    for x0 in range(src.shape[1]):
        if not alfa[y0, x0] or vis[y0, x0]:
            continue
        pts, q = [], deque([(y0, x0)])
        vis[y0, x0] = True
        while q:
            y, x = q.popleft()
            pts.append((y, x))
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = y + dy, x + dx
                if 0 <= ny < src.shape[0] and 0 <= nx < src.shape[1] and alfa[ny, nx] and not vis[ny, nx]:
                    vis[ny, nx] = True
                    q.append((ny, nx))
        ys, xs = zip(*pts)
        px = src[list(ys), list(xs)].astype(int)
        verde = np.any((px[:, 1] > px[:, 0] + 25) & (px[:, 1] > px[:, 2]))
        w = max(xs) - min(xs) + 1
        if verde or w < 40 or len(pts) < 200:
            continue
        x1, y1 = min(xs), min(ys)
        topo = np.full(w, 10**6)
        for y, x in pts:
            topo[x - x1] = min(topo[x - x1], y - y1)
        perfis.append(topo)

uniq, vistos = [], set()
for p in sorted(perfis, key=lambda p: -len(p)):
    k = tuple(p.tolist())
    if k not in vistos:
        vistos.add(k)
        uniq.append(p)
print(f"perfis distintos: {len(uniq)}; larguras {[len(p) for p in uniq]}")

topo_faixa = np.full(W, ALT - 6, dtype=float)
x = 0
i = 0
while x < W + 40:
    p = uniq[i % len(uniq)].astype(float)
    i += 1
    esc = (ALT - 10) / max(p.max(), 1)
    prof = p * esc + 2
    for j, v in enumerate(prof):
        xx = (x + j) % W
        topo_faixa[xx] = min(topo_faixa[xx], v)
    x += int(len(p) * 0.7)
    if i >= len(uniq) and x >= W:
        break
topo_faixa = np.round(topo_faixa).astype(int)

tex = np.zeros((ALT, W, 4), np.uint8)
for xx in range(W):
    tex[topo_faixa[xx]:, xx] = (*BRANCO, 255)
Image.fromarray(tex).save(SAIDA, optimize=False)

# costura em x: coluna 0 x coluna W-1 (a vizinha de W-1 no loop e a coluna 0)
dif_costura = int(abs(int(topo_faixa[0]) - int(topo_faixa[W - 1])))
passos = np.abs(np.diff(topo_faixa))
print(f"saida {SAIDA}: {W}x{ALT}")
print(f"costura x: topo col 0 = {topo_faixa[0]}, topo col {W-1} = {topo_faixa[W-1]}, diferenca = {dif_costura} px")
print(f"maior degrau entre colunas vizinhas (interno) = {int(passos.max())} px")
print(f"pixels com meia-transparencia: {int(((tex[..., 3] > 0) & (tex[..., 3] < 255)).sum())}")
