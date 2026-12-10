#!/usr/bin/env node
// Lab f765 (T4): captura as variantes de uma cena, nativo (gl_compatibility, janela) ou export web (game-smoke + Chromium).
//   node lab/f765-luz/capturar.mjs --plat=nativo|web --cena=estatica|tinta|crossfade|pocao --nomes=baseline,luz,A,B[,...]
// Nomes: baseline, baseline-sem (mesma cena SEM o efeito: base da mascara tinta/fade), luz, A, B, B-off (B com o shader
// desligado por uniform, Q2 do G1), luz-2 / B-2 (repeticao: piso de ruido da captura).
// Saida: out/t4/<plat>/<cena>/<nome>.png + <nome>.txt (posicao das luzes e estado da cena).
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const GODOT = 'D:/Dev/.tools/godot-4.7.2/Godot_v4.7.2-stable_win64_console.exe';
const SMOKE = 'D:/Dev/dev-workspace/.claude/scripts/game-smoke.mjs';
const aqui = path.dirname(fileURLToPath(import.meta.url));
const repo = path.resolve(aqui, '../..');
const args = Object.fromEntries(
  process.argv.slice(2).filter((a) => a.startsWith('--')).map((a) => a.slice(2).split(/=(.*)/s).slice(0, 2)),
);
const plat = args.plat;
const cena = args.cena;
const nomes = String(args.nomes || '').split(',').filter(Boolean);
if (!['nativo', 'web'].includes(plat) || !cena || !nomes.length) {
  console.error('uso: --plat=nativo|web --cena=<cena> --nomes=a,b,c');
  process.exit(2);
}

const PARAMS = {
  baseline: { variante: 'baseline' },
  'baseline-sem': { variante: 'baseline', efeito: '0' },
  luz: { variante: 'luz' },
  'luz-2': { variante: 'luz' },
  A: { variante: 'A' },
  B: { variante: 'B' },
  'B-2': { variante: 'B' },
  'B-off': { variante: 'B', tinta: '1' },
  // pos-T4: UI escondida (mascara de UI por diff com `baseline`) e ambiente neutro (CanvasModulate branco)
  'baseline-semui': { variante: 'baseline', semui: '1' },
  'baseline-semfundo': { variante: 'baseline', semfundo: '1' }, // v2: mascara de efeito de tinta/fade = regiao do fundo
  'luz-branco': { variante: 'luz', ambiente: 'branco' },
  'B-branco': { variante: 'B', ambiente: 'branco' },
};

const destino = path.join(aqui, 'out', args.raiz || 't4', plat, cena); // v2 (partida, ambiente neutro): --raiz=t4v2
fs.mkdirSync(destino, { recursive: true });
let falhas = 0;

for (const nome of nomes) {
  const p = PARAMS[nome];
  if (!p) {
    console.error(`nome desconhecido: ${nome}`);
    process.exit(2);
  }
  const png = path.join(destino, `${nome}.png`);
  const txt = path.join(destino, `${nome}.txt`);
  const consulta = { ...p, cena };
  if (plat === 'nativo') {
    const extra = Object.entries(consulta).map(([k, v]) => `--${k}=${v}`);
    const r = spawnSync(
      GODOT,
      ['--rendering-method', 'gl_compatibility', '--rendering-driver', 'opengl3', '--fixed-fps', '60', '--path', repo,
        'res://lab/f765-luz/LabLuz.tscn', '--', ...extra, `--captura=${png.replaceAll('\\', '/')}`],
      { encoding: 'utf8', timeout: 120000 },
    );
    const saida = `${r.stdout}${r.stderr}`;
    const erros = saida.split('\n').filter((l) => /SCRIPT ERROR|SHADER ERROR|^ERROR:/.test(l));
    console.log(`${plat}/${cena}/${nome}: exit ${r.status}${erros.length ? ` ERROS: ${erros.slice(0, 3).join(' | ')}` : ''}`);
    if (r.status !== 0 || erros.length) falhas++;
  } else {
    const url = `index.html?${new URLSearchParams({ ...consulta, congelar: '1', quadros: '90' })}`; // 90 ticks de fisica (nativo: 90 quadros a 60 fps)
    const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'f765-web-'));
    const spec = path.join(tmp, 'spec.json');
    fs.writeFileSync(
      spec,
      JSON.stringify({
        path: url,
        viewport: [360, 640],
        boot_ms: 15000,
        steps: [{ wait: 6000 }, { shots: 2, every: 400, name: 'lab', still: true }],
      }),
    );
    const out = path.join(tmp, 'saida');
    const r = spawnSync('node', [SMOKE, path.join(repo, 'export/lab-f765'), `--spec=${spec}`, `--out=${out}`], {
      encoding: 'utf8',
      timeout: 170000,
    });
    const shot = fs.existsSync(out) ? fs.readdirSync(out).find((f) => /^\d+-lab-0\.png$/.test(f)) : undefined;
    if (shot) fs.copyFileSync(path.join(out, shot), png);
    const logConsole = fs.existsSync(path.join(out, 'console.log')) ? fs.readFileSync(path.join(out, 'console.log'), 'utf8') : '';
    const linhas = logConsole.split('\n');
    const luzes = linhas.find((l) => l.includes('LAB-F765 luzes='));
    const estado = linhas.find((l) => l.includes('LAB-F765 estado'));
    fs.writeFileSync(
      txt,
      `luzes=${luzes ? luzes.slice(luzes.indexOf('luzes=') + 6).trim() : ''}\nestado=${estado ? estado.slice(estado.indexOf('estado ') + 7).trim() : 'AUSENTE'}\n`,
    );
    fs.writeFileSync(path.join(destino, `${nome}.smoke.txt`), `${r.stdout}${r.stderr}`);
    console.log(`${plat}/${cena}/${nome}: smoke exit ${r.status} png=${shot ? 'ok' : 'AUSENTE'} estado=${estado ? 'ok' : 'AUSENTE'}`);
    if (r.status !== 0 || !shot) falhas++;
    fs.rmSync(tmp, { recursive: true, force: true });
  }
}
process.exit(falhas ? 1 : 0);
