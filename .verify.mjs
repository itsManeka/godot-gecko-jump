// Oraculo do repo para o verify-wave do dev-workspace: `node .verify.mjs <wave>` (exit 0 = ok, 1 = falha, 2 = ambiente).
// Godot 4 apenas. Godot nem sempre muda o exit code em erro de script, entao o stderr e varrido atras de ERROR.
// A checagem de scripts usa .verify-compile.gd (compila todos os .gd com os autoloads registrados), porque o
// `--check-only --script` do 4.7.2 nao carrega autoload e acusa `Identifier not found: Global`.
// Caminho do Godot: env GODOT_PATH, senao `ecosystems.game-gecko.tools.godot` do workspace-config.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.dirname(fileURLToPath(import.meta.url));
const RUN_SECONDS = 10;

function workspaceTools() {
  const cfg = path.resolve(root, '..', '..', '..', '.claude', 'workspace-config.json');
  if (!fs.existsSync(cfg)) return {};
  return JSON.parse(fs.readFileSync(cfg, 'utf8')).ecosystems?.['game-gecko']?.tools ?? {};
}

function run(bin, args, timeoutMs = 120_000) {
  // maxBuffer: a saida do GUT passou do 1 MB padrao do spawnSync (ENOBUFS) com a suite crescendo.
  const r = spawnSync(bin, args, { cwd: root, encoding: 'utf8', timeout: timeoutMs, maxBuffer: 64 * 1024 * 1024 });
  const out = `${r.stdout ?? ''}${r.stderr ?? ''}`;
  return { status: r.status, out, error: r.error };
}

function warningsIn(out) {
  return out.split(/\r?\n/).filter((l) => l.startsWith('WARNING:'));
}

function errorsIn(out) {
  return out.split(/\r?\n/).filter((l) => /(SCRIPT ERROR|^ERROR:|Parse Error)/.test(l));
}

// Saida do GUT vermelho: o que falhou (linhas [Failed]/Failing/Parse Error/SCRIPT ERROR, com 1 linha de contexto, ate
// 3000 caracteres) vem antes do rabo, porque push_warning do jogo enche o fim do log e esconde a causa.
// Erro de script/parse vem antes dos [Failed], para o corte dos 3000 nao esconde-lo atras de muitas falhas de assert.
// O rabo ignora as linhas WARNING.
function gutFailureReport(plain, tailChars) {
  const lines = plain.split(/\r?\n/);
  const block = (re) => {
    const keep = new Set();
    lines.forEach((l, i) => {
      if (re.test(l)) for (let k = Math.max(0, i - 1); k <= Math.min(lines.length - 1, i + 1); k++) keep.add(k);
    });
    return [...keep].sort((a, b) => a - b).map((i) => lines[i]);
  };
  const scriptErrors = block(/Parse Error|SCRIPT ERROR/);
  const failed = block(/\[Failed\]|Failing/).filter((l) => !scriptErrors.includes(l));
  const summary = [...scriptErrors, ...failed].join('\n').slice(0, 3000);
  const tail = lines.filter((l) => !l.startsWith('WARNING:')).join('\n').slice(-tailChars);
  return `${summary ? `--- falhas ---\n${summary}\n` : ''}--- rabo ---\n${tail}`;
}

const project = fs.readFileSync(path.join(root, 'project.godot'), 'utf8');
if (!/config_version=5/.test(project)) {
  console.error('.verify.mjs: project.godot sem config_version=5 (Godot 4). O ramo Godot 3 foi removido; migre o projeto antes.');
  process.exit(2);
}
const bin = process.env.GODOT_PATH || workspaceTools().godot;
if (!bin || !fs.existsSync(bin)) {
  console.error(`.verify.mjs: Godot 4 nao encontrado (${bin ?? 'sem caminho'})`);
  process.exit(2);
}

const failures = [];
const step = (name, res) => {
  const errs = errorsIn(res.out);
  for (const w of warningsIn(res.out)) console.log(`warn ${w}`);
  if (res.error) failures.push(`${name}: ${res.error.message}`);
  else if (errs.length) failures.push(`${name}:\n  ${errs.join('\n  ')}`);
  else console.log(`ok  ${name}`);
};

step('import', run(bin, ['--headless', '--path', '.', '--import']));
step('compile all .gd', run(bin, ['--headless', '--path', '.', '-s', 'res://.verify-compile.gd']));
if (fs.existsSync(path.join(root, 'addons', 'gut'))) {
  // --fixed-fps 600: wait_frames/wait_seconds deixam de esperar em tempo real a 60 Hz (so no GUT; import, compile e run ficam sem).
  // Teto de 20 min: ~2900 testes levam ~8 min com a maquina livre e passaram de 15 min com outra suite rodando ao lado.
  const gut = run(bin, ['--headless', '--fixed-fps', '600', '--path', '.', '-s', 'addons/gut/gut_cmdln.gd', '-gdir=res://test', '-gexit'], 1_200_000);
  // Resumo do GUT 9.x: bloco "Totals" impresso por addons/gut/summary.gd (linhas "Tests   <N>" e, so se > 0,
  // "Risky/Pending   <M>"), com codigos ANSI no meio. Pending/risky nao reprovam (o teste de cena e pending de
  // proposito ate a F4): so entram na mensagem. Reprovam exit != 0, erro de script ou N = 0.
  // A guarda N = 0 / "total nao encontrado" protege so contra mudanca de formato do resumo: `test/` vazia ja sai
  // com exit 1 pelo proprio GUT.
  const gutPlain = gut.out.replace(/\x1b\[[0-9;]*m/g, '');
  const gutTotal = /^Tests\s+(\d+)\s*$/m.exec(gutPlain);
  const gutCount = gutTotal ? Number(gutTotal[1]) : null;
  const gutPendingMatch = /^Risky\/Pending\s+(\d+)\s*$/m.exec(gutPlain);
  const gutPending = gutPendingMatch ? Number(gutPendingMatch[1]) : 0;
  if (gut.error) failures.push(`gut: ${gut.error.message}`);
  else if (gut.status !== 0) failures.push(`gut: exit ${gut.status}\n${gutFailureReport(gutPlain, 2000)}`);
  else if (errorsIn(gutPlain).length) step('gut', { ...gut, out: gutPlain });
  else if (!gutCount) failures.push(`gut: nenhum teste executado (total ${gutCount ?? 'nao encontrado na saida'})\n${gutFailureReport(gutPlain, 1000)}`);
  else step(`gut (${gutCount} tests${gutPending ? `, ${gutPending} risky/pending` : ''})`, { ...gut, out: gutPlain });
}
step(`run ${RUN_SECONDS}s`, run(bin, ['--headless', '--path', '.', '--quit-after', String(RUN_SECONDS * 60)]));

if (failures.length) {
  console.error(`FAIL\n${failures.join('\n')}`);
  process.exit(1);
}
console.log('PASS');
