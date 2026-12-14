# -*- coding: utf-8 -*-
"""Prova em cinza do #41 (acessibilidade sem cor). Uso: python prova_cinza_41.py [--folhas | --plataformas [--saida <png>]]

Com --plataformas le o quadro 0 de idle_s das folhas assets/plataformas/<familia>/<familia>.png (quadro 128),
mede os 6 pares na peca natural de 96 (colunas 16..112; criterio do T8) e compoe cada cor nas larguras
120/112/100/88 como o jogo (scenes/Platform.gd: ponta_L colunas 0..36, miolo colunas 36..92 repetidas 1:1 com a
ultima recortada, ponta_R colunas 92..128), medindo de novo por par. O topo opaco e so informado. NAO grava em
refs/ (prancha aprovada intocada): sem --saida so imprime; --saida <caminho> grava a prancha (e recusa refs/).
Sem argumento, le as folhas novas para as plataformas (6 pares) e, para os geckos, o quadro 0 da animacao idle da
folha unica assets/gecko/gecko.png recolorida nas 4 cores (mesma regra do --folhas), e regrava a prancha refs/.

Com --folhas le a folha unica assets/gecko/gecko.png (verde, `variante_base`; linhas e quadros pelo
assets/gecko/gecko.json), gera as 4 cores com a regra do PaletaRecolor.gd (so o RGB exato dos 3 tons de corpo
troca; rampas lidas de GeckoVariantes.VARIANTES em scripts/GeckoVariantes.gd) e compara as 4 cores quadro a
quadro (mesma animacao e indice), com os mesmos limiares; nao grava prancha. Sem nenhum par medido (folha,
json ou rampas ausentes/invalidos) sai 1: nunca "verde" sem medir. Sem Pillow sai 3 (pre-voo, antes de medir).

Converte as pecas de plataforma (96 px) e o quadro 0 do idle dos geckos (lado do quadro lido do gecko.json) para
cinza e grava assets/src/refs/prova-cinza-41.png (deterministico, sem metadado). Cor sem gecko na folha vira
placeholder "PENDENTE" e a metrica usa so os pares existentes.

Cinza: Rec.601, L = (299*R + 587*G + 114*B + 500) // 1000 (inteiro, arredondado).
Alfa: pixel "opaco" se A >= 128.

Metrica por par (A, B) do mesmo grupo:
  MAD = media de |L_A - L_B| sobre pixels opacos nos DOIS (interseccao), em niveis 0..255.
  XOR = pixels opacos em exatamente um / pixels opacos em pelo menos um (uniao), em %.
Par PASS se MAD >= LIMIAR_MAD OU XOR >= LIMIAR_XOR (distinguivel por tom ou por silhueta).

Limiar (fixado antes de rodar, nao ajustado ao resultado):
  LIMIAR_MAD = 10 niveis (~4% da escala; o doc de arte fixa degraus de 25-48 entre as ancoras,
               10 e uma folga bem abaixo disso, ainda visivel a 360 px sem cor).
  LIMIAR_XOR = 5 % (silhueta que muda em 1 de cada 20 pixels e perceptivel como forma).
"""
import hashlib
import json
import os
import re
import sys
from itertools import combinations

sys.dont_write_bytecode = True

try:
    from PIL import Image
except ImportError:
    print("pre-voo: falta Pillow (pip install Pillow)")
    sys.exit(3)

AQUI = os.path.dirname(os.path.abspath(__file__))
REFS = os.path.join(AQUI, "refs")
SAIDA = os.path.join(REFS, "prova-cinza-41.png")

ORDEM = ["amarelo", "verde", "azul", "vermelho"]
ESCALA = 4
MARGEM = 16
FUNDO = 40
CINZA_PLACEHOLDER = 96
LIMIAR_MAD = 10.0
LIMIAR_XOR = 5.0
ALFA_MIN = 128

# fonte 3x5 em pixels para o rotulo do placeholder
GLIFOS = {
    "P": ["111", "101", "111", "100", "100"],
    "E": ["111", "100", "111", "100", "111"],
    "N": ["101", "111", "111", "111", "101"],
    "D": ["110", "101", "101", "101", "110"],
    "T": ["111", "010", "010", "010", "010"],
}


def luma(r, g, b):
    return (299 * r + 587 * g + 114 * b + 500) // 1000


def carregar(nome):
    caminho = os.path.join(REFS, nome)
    if not os.path.exists(caminho):
        return None
    im = Image.open(caminho).convert("RGBA")
    return [(luma(r, g, b), a) for (r, g, b, a) in im.getdata()], im.size


def para_cinza(dados):
    """dados -> imagem LA."""
    px, size = dados
    im = Image.new("LA", size)
    im.putdata([(l, a) for (l, a) in px])
    return im


def par(a, b):
    pa, pb = a[0], b[0]
    soma = n_inter = n_xor = n_uni = 0
    for (la, aa), (lb, ab) in zip(pa, pb):
        oa, ob = aa >= ALFA_MIN, ab >= ALFA_MIN
        if oa or ob:
            n_uni += 1
            if oa and ob:
                n_inter += 1
                soma += abs(la - lb)
            else:
                n_xor += 1
    mad = soma / n_inter if n_inter else 0.0
    xor = 100.0 * n_xor / n_uni if n_uni else 0.0
    return mad, xor


def grupo(titulo, dados):
    falhas = 0
    minimo = None
    print("[%s] pares=%d (MAD>=%.0f OU XOR>=%.0f%%)" % (titulo, len(list(combinations(dados, 2))), LIMIAR_MAD, LIMIAR_XOR))
    for ca, cb in combinations(dados, 2):
        mad, xor = par(dados[ca], dados[cb])
        ok = mad >= LIMIAR_MAD or xor >= LIMIAR_XOR
        falhas += 0 if ok else 1
        # "folga" do par = maior razao entre as duas metricas e seus limiares
        folga = max(mad / LIMIAR_MAD, xor / LIMIAR_XOR)
        minimo = folga if minimo is None else min(minimo, folga)
        print("  %s x %s: MAD=%.2f XOR=%.2f%% -> %s" % (ca, cb, mad, xor, "PASS" if ok else "FAIL"))
    print("  minimo do grupo (folga sobre o limiar, >=1.00 passa): %s | falhas=%d" % (
        "n/a" if minimo is None else "%.2f" % minimo, falhas))
    return dados, falhas


def desenhar_rotulo(im, texto, cx, cy, esc, cor):
    larg = len(texto) * 4 - 1
    x0 = cx - (larg * esc) // 2
    y0 = cy - (5 * esc) // 2
    for i, ch in enumerate(texto):
        for ry, linha in enumerate(GLIFOS[ch]):
            for rx, bit in enumerate(linha):
                if bit == "1":
                    px = x0 + (i * 4 + rx) * esc
                    py = y0 + ry * esc
                    for dy in range(esc):
                        for dx in range(esc):
                            im.putpixel((px + dx, py + dy), cor)


def celula(dados, size, escala):
    """Imagem L ampliada com inteiro (nearest) + mascara."""
    la = para_cinza(dados)
    la = la.resize((size[0] * escala, size[1] * escala), Image.NEAREST)
    return la


QUADRO = 64
EXTRA = ("powerup",)  # animacao de efeito; as demais sao "corpo" no resumo

FOLHA_GECKO = os.path.join(AQUI, "..", "gecko", "gecko.png")
JSON_GECKO = os.path.join(AQUI, "..", "gecko", "gecko.json")
VARIANTES_GD = os.path.join(AQUI, "..", "..", "scripts", "GeckoVariantes.gd")


class EntradaAusente(Exception):
    """Arquivo de entrada ausente ou com formato inesperado (o --folhas sai 1 com a mensagem)."""


def _hex_rgb(h):
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16))


def ler_rampas(caminho=None):
    """(cor_base, {cor: [(r,g,b) x3]}) lidos de `GeckoVariantes.gd` (VARIANTES e COR_BASE), nomes em minusculo."""
    caminho = caminho or VARIANTES_GD
    if not os.path.exists(caminho):
        raise EntradaAusente("rampas: %s nao existe" % caminho)
    with open(caminho, encoding="utf-8") as f:
        texto = f.read()
    base = re.search(r"const\s+COR_BASE\s*:?=\s*Enums\.COLOR\.(\w+)", texto)
    bloco = re.search(r"const\s+VARIANTES\s*:?=\s*\{(.*?)\n\}", texto, re.S)
    if not base or not bloco:
        raise EntradaAusente("rampas: COR_BASE/VARIANTES nao encontrados em %s" % caminho)
    rampas = {}
    for cor, lista in re.findall(r"Enums\.COLOR\.(\w+)\s*:\s*\[([^\]]*)\]", bloco.group(1)):
        tons = [_hex_rgb(h) for h in re.findall(r'"(#[0-9a-fA-F]{6})"', lista)]
        rampas[cor.lower()] = tons
    cor_base = base.group(1).lower()
    if cor_base not in rampas or any(len(t) != 3 for t in rampas.values()):
        raise EntradaAusente("rampas: cor base ou rampa de 3 tons invalida em %s" % caminho)
    return cor_base, rampas


def recolorir(im, de, para):
    """Regra do PaletaRecolor.recolorir_imagem: so o RGB exato de `de[i]` vira `para[i]`; alfa nunca muda;
    alfa 0 e tom desconhecido ficam como estao. Devolve imagem RGBA nova."""
    mapa = {de[i]: para[i] for i in range(len(de))}
    out = []
    for (r, g, b, a) in im.convert("RGBA").getdata():
        novo = mapa.get((r, g, b)) if a != 0 else None
        out.append((novo[0], novo[1], novo[2], a) if novo else (r, g, b, a))
    res = Image.new("RGBA", im.size)
    res.putdata(out)
    return res


def folhas_recoloridas(folha=None, rampas_gd=None):
    """{cor: imagem RGBA} da folha unica recolorida para cada cor do jogo (a base fica identica)."""
    folha = folha or FOLHA_GECKO
    if not os.path.exists(folha):
        raise EntradaAusente("folha nova: %s nao existe (a folha por cor assets/gecko-<cor>.png saiu na f746)" % folha)
    cor_base, rampas = ler_rampas(rampas_gd)
    im = Image.open(folha).convert("RGBA")
    return {cor: recolorir(im, rampas[cor_base], rampas[cor]) for cor in ORDEM if cor in rampas}


def animacoes(caminho=None):
    """[(nome, linha, n_quadros)] de assets/gecko/gecko.json (1a direcao de cada animacao), e o lado do quadro."""
    caminho = caminho or JSON_GECKO
    if not os.path.exists(caminho):
        raise EntradaAusente("json da folha: %s nao existe" % caminho)
    with open(caminho, encoding="utf-8") as f:
        dados = json.load(f)
    meta = dados.get("spritekiln", {})
    lista = []
    for nome, anim in meta.get("animations", {}).items():
        d = next(iter(anim["directions"].values()))
        lista.append((nome, d["row"], len(d["frames"])))
    if not lista:
        raise EntradaAusente("json da folha: sem animacoes em %s" % caminho)
    return lista, meta.get("frame_size", QUADRO)


def recortar(dados, size, linha, col, lado=QUADRO):
    """Dados (luma, alfa) do quadro (linha, col) de uma folha com quadros lado x lado."""
    px, _ = dados
    larg = size[0]
    x0, y0 = col * lado, linha * lado
    out = []
    for y in range(y0, y0 + lado):
        base = y * larg
        out.extend(px[base + x0 : base + x0 + lado])
    return out, (lado, lado)


def folhas(folha=None, json_gecko=None, rampas_gd=None):
    """Modo --folhas: compara as 4 cores quadro a quadro (mesma animacao e indice), mesmos limiares.

    Sai 1 se nao houver par medido (entrada ausente ou folha menor que o json) ou se algum par falhar.
    """
    print("formula: L = (299*R + 587*G + 114*B + 500) // 1000 (Rec.601, inteiro); alfa opaco >= %d" % ALFA_MIN)
    print("[folhas] assets/gecko/gecko.png recolorida pelas rampas do jogo (MAD>=%.0f OU XOR>=%.0f%%), par por quadro" % (
        LIMIAR_MAD, LIMIAR_XOR))
    try:
        imagens = folhas_recoloridas(folha, rampas_gd)
        lista, lado = animacoes(json_gecko)
    except EntradaAusente as e:
        print("ERRO: %s" % e)
        print("pares=0 falhas=0 -> FAIL (nada medido)")
        return 1
    sheets = {c: carregar_im(im) for c, im in imagens.items()}
    total = falhas = falhas_corpo = falhas_extra = 0
    for nome, linha, n in lista:
        for col in range(n):
            quadros = {}
            for c, (d, size) in sheets.items():
                if (col + 1) * lado > size[0] or (linha + 1) * lado > size[1]:
                    continue
                quadros[c] = recortar((d, size), size, linha, col, lado)
            for ca, cb in combinations(quadros, 2):
                mad, xor = par(quadros[ca], quadros[cb])
                ok = mad >= LIMIAR_MAD or xor >= LIMIAR_XOR
                total += 1
                if not ok:
                    falhas += 1
                    if nome in EXTRA:
                        falhas_extra += 1
                    else:
                        falhas_corpo += 1
                print("  %s[%d] %s x %s: MAD=%.2f XOR=%.2f%% -> %s" % (
                    nome, col, ca, cb, mad, xor, "PASS" if ok else "FAIL"))
    print("pares=%d falhas=%d (corpo=%d, %s=%d)" % (total, falhas, falhas_corpo, "/".join(EXTRA), falhas_extra))
    if total == 0:
        print("ERRO: nenhum par medido -> FAIL")
        return 1
    return 1 if falhas else 0


def carregar_im(im):
    return [(luma(r, g, b), a) for (r, g, b, a) in im.getdata()], im.size


ANIMACAO_PRANCHA = "idle"


def geckos_idle0(folha=None, json_gecko=None, rampas_gd=None):
    """({cor: dados do quadro 0 da animacao idle}, lado do quadro) a partir da folha unica recolorida (a mesma regra
    do --folhas: folhas_recoloridas + recortar). Levanta EntradaAusente se a folha, o json ou a animacao faltam."""
    imagens = folhas_recoloridas(folha, rampas_gd)
    lista, lado = animacoes(json_gecko)
    linha = next((l for n, l, _ in lista if n == ANIMACAO_PRANCHA), None)
    if linha is None:
        raise EntradaAusente("json da folha: animacao %s ausente" % ANIMACAO_PRANCHA)
    geckos = {}
    for cor, im in imagens.items():
        dados = carregar_im(im)
        size = dados[1]
        if lado > size[0] or (linha + 1) * lado > size[1]:
            raise EntradaAusente("folha menor que o json: quadro 0 de %s fora da imagem" % ANIMACAO_PRANCHA)
        geckos[cor] = recortar(dados, size, linha, 0, lado)
    return geckos, lado


LARGURAS = [120, 112, 100, 88]
PONTA = 20  # patch_margin_left/right do NinePatchRect
MIOLO = 56  # largura de cada repeticao do miolo: colunas 36..92 do quadro, 1:1; a ultima e recortada
FOLGA = 16  # folga do quadro 128 de cada lado da peca de 96: as pontas passam para fora do corpo
COL_MIOLO_INI = 36  # Platform.gd: COL_MIOLO
COL_MIOLO_FIM = 92  # Platform.gd: COL_MIOLO_FIM / COL_PONTA_DIR
TOPO_MAX = 2  # topo opaco do desenho no quadro (criterio do T2/C1548, so informado aqui)

# Folhas de plataforma da esteira (E9): assets/plataformas/<familia>/<familia>.{png,json}.
# Peca = colunas 16..112 do quadro 128 (folga de 16 px por lado, ilhota.yaml:22-24), quadro 0 de idle_s.
FAMILIA = {"amarelo": "mel", "verde": "grama", "azul": "gelo", "vermelho": "cogumelo"}
PLATAFORMAS_DIR = os.path.join(AQUI, "..", "plataformas")
CLIPE_IDLE_0 = "idle_s_0"
PECA_X = 16
PECA_W = 96


def montar(im, largura):
    """Compoe a plataforma como o jogo (scenes/Platform.gd::_atualizar_fatias), a partir do quadro 128 inteiro:
    ponta_L = colunas 0..36 (inclui a folga), miolo = colunas 36..92 repetidas 1:1 (a ultima recortada),
    ponta_R = colunas 92..128. Corpo = largura; a folga de 16 px de cada lado fica no canvas (largura + 32),
    com a origem do corpo em x = FOLGA.
    """
    altura = im.size[1]
    miolo_w = largura - 2 * PONTA
    out = Image.new("RGBA", (largura + 2 * FOLGA, altura), (0, 0, 0, 0))
    out.paste(im.crop((0, 0, COL_MIOLO_INI, altura)), (0, 0))
    for x in range(miolo_w):
        src = COL_MIOLO_INI + (x % MIOLO)
        out.paste(im.crop((src, 0, src + 1, altura)), (COL_MIOLO_INI + x, 0))
    out.paste(im.crop((COL_MIOLO_FIM, 0, im.size[0], altura)), (COL_MIOLO_INI + miolo_w, 0))
    return out


def topo_opaco(im):
    """Indice da primeira linha com alfa >= ALFA_MIN (None se vazia)."""
    larg, alt = im.size
    for y in range(alt):
        for x in range(larg):
            if im.getpixel((x, y))[3] >= ALFA_MIN:
                return y
    return None


def quadro_idle0(cor):
    """Quadro 0 de idle_s da folha da familia da cor, RGBA. A regiao vem do json da folha (frames.idle_s_0)."""
    familia = FAMILIA[cor]
    base = os.path.join(PLATAFORMAS_DIR, familia, familia)
    if not os.path.exists(base + ".json") or not os.path.exists(base + ".png"):
        raise EntradaAusente("folha da familia %s ausente em %s (.json/.png)" % (familia, base))
    with open(base + ".json", encoding="utf-8") as f:
        meta = json.load(f)
    r = meta["frames"][CLIPE_IDLE_0]["frame"]
    im = Image.open(base + ".png").convert("RGBA")
    return im.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"]))


def peca_natural(cor):
    """Peca de 96 (colunas 16..112) do quadro 0 de idle_s, altura inteira do quadro (RGBA)."""
    quadro = quadro_idle0(cor)
    return quadro.crop((PECA_X, 0, PECA_X + PECA_W, quadro.size[1]))


def plataformas(saida):
    """Modo --plataformas: quadro 0 de idle_s das folhas de plataforma (assets/plataformas/<familia>/).
    Mede os 6 pares na peca natural de 96 (criterio do T8) e, depois, a composicao do jogo nas larguras
    120/112/100/88 (ver montar). Reporta o pior caso de cada par entre as larguras. O limiar nao muda.

    Nao grava em refs/: a unica gravacao possivel e a prancha de --saida.
    """
    print("formula: L = (299*R + 587*G + 114*B + 500) // 1000 (Rec.601, inteiro); alfa opaco >= %d" % ALFA_MIN)
    print("[plataformas] folhas assets/plataformas/<familia>/<familia>.png, quadro 0 de %s (128), peca x=%d..%d (%d px)" % (
        CLIPE_IDLE_0, PECA_X, PECA_X + PECA_W, PECA_W))
    quadros = {}
    try:
        for cor in ORDEM:
            quadros[cor] = quadro_idle0(cor)
    except (EntradaAusente, KeyError, OSError) as e:
        print("ERRO: %s" % e)
        print("pares=0 falhas=0 -> FAIL (nada medido)")
        return 1
    pecas = {c: q.crop((PECA_X, 0, PECA_X + PECA_W, q.size[1])) for c, q in quadros.items()}
    for cor in ORDEM:
        p = pecas[cor]
        bbox = p.getchannel("A").point(lambda a: 255 if a >= ALFA_MIN else 0).getbbox()
        print("  %s (%s): peca %dx%d, topo opaco y=%s, bbox=%s (info: topo <= %d e criterio do T2, nao do T8)" % (
            cor, FAMILIA[cor], p.size[0], p.size[1], topo_opaco(p), bbox, TOPO_MAX))
    falhas = 0
    dados96 = {c: carregar_im(p) for c, p in pecas.items()}
    print("[pares natural 96] MAD>=%.0f OU XOR>=%.0f%%" % (LIMIAR_MAD, LIMIAR_XOR))
    total96 = 0
    for ca, cb in combinations(dados96, 2):
        mad, xor = par(dados96[ca], dados96[cb])
        ok = mad >= LIMIAR_MAD or xor >= LIMIAR_XOR
        total96 += 1
        falhas += 0 if ok else 1
        print("  %s x %s: MAD=%.2f XOR=%.2f%% -> %s" % (ca, cb, mad, xor, "PASS" if ok else "FAIL"))
    print("pares96=%d falhas=%d" % (total96, falhas))
    print("[larguras compostas do jogo %s] MAD>=%.0f OU XOR>=%.0f%%" % (
        "/".join(str(w) for w in LARGURAS), LIMIAR_MAD, LIMIAR_XOR))
    total = 0
    celulas = {}
    pior = {}
    for w in LARGURAS:
        montadas = {c: montar(quadros[c], w) for c in ORDEM}
        celulas[w] = montadas
        dados = {c: carregar_im(m) for c, m in montadas.items()}
        for ca, cb in combinations(dados, 2):
            mad, xor = par(dados[ca], dados[cb])
            ok = mad >= LIMIAR_MAD or xor >= LIMIAR_XOR
            total += 1
            falhas += 0 if ok else 1
            folga = max(mad / LIMIAR_MAD, xor / LIMIAR_XOR)
            if (ca, cb) not in pior or folga < pior[(ca, cb)][0]:
                pior[(ca, cb)] = (folga, w, mad, xor, ok)
            print("  w=%d %s x %s: MAD=%.2f XOR=%.2f%% -> %s" % (w, ca, cb, mad, xor, "PASS" if ok else "FAIL"))
    print("paresLarguras=%d falhas_total=%d" % (total, falhas))
    print("[pior caso por par entre as larguras (menor folga)]")
    for (ca, cb), (folga, w, mad, xor, ok) in pior.items():
        print("  %s x %s: w=%d MAD=%.2f XOR=%.2f%% folga=%.2f -> %s" % (
            ca, cb, w, mad, xor, folga, "PASS" if ok else "FAIL"))
    if saida:
        alt = pecas[ORDEM[0]].size[1]
        wmax = max(LARGURAS) + 2 * FOLGA
        altura = MARGEM + len(ORDEM) * (alt * ESCALA + MARGEM)
        largura = MARGEM + len(LARGURAS) * (wmax * ESCALA + MARGEM)
        prancha = Image.new("L", (largura, altura), FUNDO)
        for r, cor in enumerate(ORDEM):
            for c, w in enumerate(LARGURAS):
                im = celulas[w][cor]
                la = para_cinza(carregar_im(im)).resize((im.size[0] * ESCALA, im.size[1] * ESCALA), Image.NEAREST)
                prancha.paste(
                    la.getchannel("L"),
                    (MARGEM + c * (wmax * ESCALA + MARGEM), MARGEM + r * (alt * ESCALA + MARGEM)),
                    la.getchannel("A").point(lambda a: 255 if a >= ALFA_MIN else 0),
                )
        prancha.save(saida, format="PNG", optimize=False, compress_level=9)
        print("saida: %s (%dx%d)" % (saida, largura, altura))
    return 1 if falhas else 0


def main():
    if len(sys.argv) > 1:
        if sys.argv[1] == "--folhas" and len(sys.argv) == 2:
            return folhas()
        if sys.argv[1] == "--plataformas":
            resto = sys.argv[2:]
            if not resto:
                return plataformas(None)
            if len(resto) == 2 and resto[0] == "--saida":
                destino = os.path.abspath(resto[1])
                if os.path.dirname(destino) == os.path.abspath(REFS):
                    print("--saida nao pode gravar em refs/")
                    return 2
                return plataformas(destino)
        print("uso: python prova_cinza_41.py [--folhas | --plataformas [--saida <caminho.png>]]")
        return 2
    print("formula: L = (299*R + 587*G + 114*B + 500) // 1000 (Rec.601, inteiro); alfa opaco >= %d" % ALFA_MIN)
    try:
        plats = {cor: carregar_im(peca_natural(cor)) for cor in ORDEM}
    except (EntradaAusente, KeyError, OSError) as e:
        print("ERRO: %s" % e)
        return 1
    _, f1 = grupo("plataformas (folhas, peca 96)", plats)
    try:
        geckos, lado = geckos_idle0()
    except (EntradaAusente, KeyError, OSError) as e:
        print("ERRO: %s" % e)
        return 1
    _, f2 = grupo("geckos (folha, quadro 0 de idle)", geckos)
    for cor in ORDEM:
        if cor not in geckos:
            print("gecko %s: PENDENTE" % cor)

    gw, gh = lado * ESCALA, lado * ESCALA
    alt = plats[ORDEM[0]][1][1]
    pw, ph = 96 * ESCALA, alt * ESCALA
    largura = MARGEM + 4 * (pw + MARGEM)
    altura = MARGEM + gh + MARGEM + ph + MARGEM
    prancha = Image.new("L", (largura, altura), FUNDO)

    # linha dos geckos (centralizados sobre a coluna de plataforma)
    for i, cor in enumerate(ORDEM):
        x = MARGEM + i * (pw + MARGEM) + (pw - gw) // 2
        y = MARGEM
        if cor in geckos:
            la = celula(geckos[cor], (lado, lado), ESCALA)
            prancha.paste(la.getchannel("L"), (x, y), la.getchannel("A").point(lambda a: 255 if a >= ALFA_MIN else 0))
        else:
            prancha.paste(CINZA_PLACEHOLDER, (x, y, x + gw, y + gh))
            desenhar_rotulo(prancha, "PENDENTE", x + gw // 2, y + gh // 2, 3, FUNDO)
    # linha das plataformas
    for i, cor in enumerate(ORDEM):
        x = MARGEM + i * (pw + MARGEM)
        y = MARGEM + gh + MARGEM
        if cor in plats:
            la = celula(plats[cor], (96, alt), ESCALA)
            prancha.paste(la.getchannel("L"), (x, y), la.getchannel("A").point(lambda a: 255 if a >= ALFA_MIN else 0))
        else:
            prancha.paste(CINZA_PLACEHOLDER, (x, y, x + pw, y + ph))
            desenhar_rotulo(prancha, "PENDENTE", x + pw // 2, y + ph // 2, 3, FUNDO)

    prancha.save(SAIDA, format="PNG", optimize=False, compress_level=9)
    with open(SAIDA, "rb") as f:
        h = hashlib.sha256(f.read()).hexdigest()
    print("saida: %s (%dx%d)" % (SAIDA, largura, altura))
    print("sha256: %s" % h)
    return 1 if (f1 or f2) else 0


if __name__ == "__main__":
    sys.exit(main())
