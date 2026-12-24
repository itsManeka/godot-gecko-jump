// Lote de medicao do bot (test/medicao/lote_medicao.gd), fora da suite principal. Saida em export/medicao/ (ignorada).
//   node test/medicao/rodar-lote.mjs fatia --perfil dono --de 1 --ate 40 [--curva res://...tres] [--pasta <dir>]
//       [--atraso <ticks>] [--erro <px>] [--forma <desvio>]      (os tres ultimos so para calibrar)
//   node test/medicao/rodar-lote.mjs juntar [--pasta <dir>]      -> <pasta>/medicao.json
// Cada chamada e um processo Godot com APPDATA proprio. Godot: env GODOT_PATH, senao o workspace-config.
import { spawn, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const raiz = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const FIM_DO_GUT = /---- (All tests passed!|\d+ pending\/risky tests\.|\d+ failing tests|\d+ assert\(s\) in .* failed) ----/;
const SAIDA_GUT_MS = 10_000;

function godot() {
  if (process.env.GODOT_PATH) return process.env.GODOT_PATH;
  const cfg = path.resolve(raiz, '..', '..', '..', '.claude', 'workspace-config.json');
  return JSON.parse(fs.readFileSync(cfg, 'utf8')).ecosystems['game-gecko'].tools.godot;
}

const git = (...args) => spawnSync('git', ['-C', raiz, ...args], { encoding: 'utf8' }).stdout.trim();

const [modo, ...resto] = process.argv.slice(2);
const opcoes = {};
for (let i = 0; i < resto.length; i += 2) opcoes[resto[i].replace(/^--/, '')] = resto[i + 1];
const aceitas = ['perfil', 'de', 'ate', 'curva', 'pasta', 'atraso', 'erro', 'forma'];
if (
  !['fatia', 'juntar'].includes(modo) ||
  Object.entries(opcoes).some(([nome, valor]) => !aceitas.includes(nome) || valor === undefined) ||
  (modo === 'fatia' && !(opcoes.perfil && opcoes.de && opcoes.ate))
) {
  console.error('uso: rodar-lote.mjs fatia --perfil P --de N --ate M [--curva res://] [--pasta D] [--atraso T] [--erro PX] [--forma S]');
  console.error('     rodar-lote.mjs juntar [--pasta D]');
  process.exit(2);
}

const dados = fs.mkdtempSync(path.join(os.tmpdir(), 'gecko-lote-'));
const env = {
  ...process.env,
  APPDATA: dados,
  XDG_DATA_HOME: dados,
  LOTE_MODO: modo,
  LOTE_COMMIT: git('rev-parse', 'HEAD'),
  LOTE_SUJO: git('status', '--porcelain') ? '1' : '0',
};
for (const nome of aceitas) env[`LOTE_${nome.toUpperCase()}`] = opcoes[nome] ?? '';
if (opcoes.pasta) env.LOTE_PASTA = path.resolve(opcoes.pasta).replaceAll('\\', '/');

const argumentos = [
  '--headless', '--fixed-fps', '60', '--path', raiz, '-s', 'addons/gut/gut_cmdln.gd',
  '-gdir=res://test/medicao', '-gprefix=lote_', '-gexit',
];
const filho = spawn(godot(), argumentos, { cwd: raiz, env, stdio: ['ignore', 'pipe', 'pipe'] });
let saida = '';
let preso = false;
let espera;
const ler = (parte) => {
  saida += parte;
  if (espera || !FIM_DO_GUT.test(saida.replace(/\x1b\[[0-9;]*m/g, ''))) return;
  // O Godot as vezes imprime o resumo e nao encerra
  espera = setTimeout(() => {
    preso = true;
    if (process.platform === 'win32') spawnSync('taskkill', ['/F', '/T', '/PID', String(filho.pid)]);
    else filho.kill('SIGKILL');
  }, SAIDA_GUT_MS);
};
filho.stdout.setEncoding('utf8').on('data', ler);
filho.stderr.setEncoding('utf8').on('data', ler);
filho.on('close', (codigo) => {
  clearTimeout(espera);
  const limpa = saida.replace(/\x1b\[[0-9;]*m/g, '');
  const linhas = limpa.split(/\r?\n/);
  const erros = linhas.filter((l) => /(SCRIPT ERROR|^ERROR:|Parse Error|\[Failed\])/.test(l));
  const verde = /---- All tests passed! ----/.test(limpa) && (preso || codigo === 0) && erros.length === 0;
  for (const linha of linhas.map((l) => l.trim()).filter((l) => l.startsWith('LOTE '))) console.log(linha);
  if (!verde) console.error(`FALHOU (exit ${codigo})\n${erros.slice(0, 20).join('\n')}\n${limpa.slice(-2000)}`);
  try {
    fs.rmSync(dados, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
  } catch (e) {
    console.log(`warn pasta temporaria nao apagada (${e.message})`);
  }
  process.exit(verde ? 0 : 1);
});
