// Gera o `ranking_local.cfg` de prod do Gecko Jump (f724 T3).
// Uso: node .github/scripts/gerar-ranking-cfg.mjs [--root=<dir>] [--out=<arquivo>] [--key-file=<arquivo>] [--force]
// A chave vem de GECKO_FIREBASE_API_KEY ou de --key-file (arquivo fora do git). Nunca e impressa, nem em erro.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

export const ENV_CHAVE = 'GECKO_FIREBASE_API_KEY';
export const API_BASE_URL_PROD = 'https://chumgames-prod.web.app/api';
export const PADRAO_CHAVE = /^AIza[0-9A-Za-z_-]{35}$/;
export const ENV_GOOGLE_ID = 'GECKO_GOOGLE_WEB_CLIENT_ID';
export const PADRAO_GOOGLE_ID = /^[0-9]+-[a-z0-9]+\.apps\.googleusercontent\.com$/;
const SAIDA_PADRAO = 'ranking_local.cfg';

export function montarCfg(chave, googleId) {
  const base = `[ranking]\nambiente="prod"\napi_base_url="${API_BASE_URL_PROD}"\nfirebase_api_key="${chave}"\n`;
  return googleId ? `${base}google_web_client_id="${googleId}"\n` : base;
}

export function validarChave(chave) {
  if (chave === undefined || chave === null) return 'chave ausente (defina GECKO_FIREBASE_API_KEY ou --key-file)';
  if (chave.trim() === '') return 'chave vazia';
  if (!PADRAO_CHAVE.test(chave.trim())) return 'chave fora do formato Google (AIza + 35 caracteres)';
  return null;
}

export function dentroDaRaiz(raiz, alvo) {
  const rel = path.relative(raiz, alvo);
  return rel !== '' && !rel.startsWith('..') && !path.isAbsolute(rel);
}

// Confinamento pelo caminho real: sobe ate o ancestral existente mais proximo do alvo (link pendente conta como
// existente e e resolvido; se nao resolve, recusa), resolve-o e reanexa o resto. Symlink/junction que escapa = false.
export function dentroDaRaizReal(raiz, alvo) {
  try {
    const raizReal = fs.realpathSync.native(raiz);
    const resto = [];
    let atual = alvo;
    for (;;) {
      let existe = true;
      try {
        fs.lstatSync(atual);
      } catch (e) {
        if (e.code !== 'ENOENT') return false;
        existe = false;
      }
      if (existe) break;
      const pai = path.dirname(atual);
      if (pai === atual) return false;
      resto.unshift(path.basename(atual));
      atual = pai;
    }
    return dentroDaRaiz(raizReal, path.join(fs.realpathSync.native(atual), ...resto));
  } catch {
    return false;
  }
}

const LIMITE_KEY_FILE = 1024;

function lerArgs(argv) {
  const r = { force: false };
  for (const a of argv) {
    if (a === '--force') r.force = true;
    else if (a.startsWith('--root=')) r.root = a.slice(7);
    else if (a.startsWith('--out=')) r.out = a.slice(6);
    else if (a.startsWith('--key-file=')) r.keyFile = a.slice(11);
    else return { erro: `argumento desconhecido: ${a.split('=')[0]}` };
  }
  return r;
}

// Retorna { code, stdout, stderr }; nenhum texto contem a chave.
export function gerar({ argv, env, defaultRoot }) {
  const args = lerArgs(argv);
  if (args.erro) return { code: 2, stdout: '', stderr: `gerar-ranking-cfg: ${args.erro}\n` };
  const raiz = path.resolve(args.root ?? defaultRoot);
  const alvo = path.resolve(raiz, args.out ?? SAIDA_PADRAO);
  if (!dentroDaRaiz(raiz, alvo)) {
    return { code: 2, stdout: '', stderr: 'gerar-ranking-cfg: caminho de saida fora da raiz do projeto\n' };
  }
  let chave = env[ENV_CHAVE];
  if (args.keyFile !== undefined) {
    try {
      const st = fs.statSync(path.resolve(args.keyFile));
      if (!st.isFile() || st.size > LIMITE_KEY_FILE) {
        return {
          code: 2,
          stdout: '',
          stderr: 'gerar-ranking-cfg: --key-file deve ser arquivo regular de ate 1024 bytes\n',
        };
      }
      chave = fs.readFileSync(path.resolve(args.keyFile), 'utf8');
    } catch {
      return { code: 2, stdout: '', stderr: 'gerar-ranking-cfg: nao foi possivel ler --key-file\n' };
    }
  }
  const motivo = validarChave(chave);
  if (motivo) return { code: 2, stdout: '', stderr: `gerar-ranking-cfg: ${motivo}\n` };
  const googleBruto = env[ENV_GOOGLE_ID];
  const googleId = googleBruto === undefined ? '' : googleBruto.trim();
  if (googleId !== '' && !PADRAO_GOOGLE_ID.test(googleId)) {
    return {
      code: 2,
      stdout: '',
      stderr: `gerar-ranking-cfg: ${ENV_GOOGLE_ID} fora do formato (<numero>-<hash>.apps.googleusercontent.com)\n`,
    };
  }
  if (!dentroDaRaizReal(raiz, alvo)) {
    return { code: 2, stdout: '', stderr: 'gerar-ranking-cfg: caminho de saida fora da raiz do projeto\n' };
  }
  if (fs.existsSync(alvo) && !args.force) {
    return {
      code: 2,
      stdout: '',
      stderr: 'gerar-ranking-cfg: arquivo de saida ja existe; use --force para sobrescrever\n',
    };
  }
  fs.mkdirSync(path.dirname(alvo), { recursive: true });
  fs.writeFileSync(alvo, montarCfg(chave.trim(), googleId), 'utf8');
  return { code: 0, stdout: 'ambiente gerado: prod\n', stderr: '' };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const defaultRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
  const r = gerar({ argv: process.argv.slice(2), env: process.env, defaultRoot });
  if (r.stdout) process.stdout.write(r.stdout);
  if (r.stderr) process.stderr.write(r.stderr);
  process.exit(r.code);
}
