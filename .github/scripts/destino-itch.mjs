// Escolhe o destino do butler (`<usuario>/<jogo>:<canal>`) pelo sufixo da tag.
// Uso (CI): ITCH_TAG=<tag> ITCH_TARGET_RC=<destino> ITCH_TARGET_FINAL=<destino> node .github/scripts/destino-itch.mjs
// Sucesso: stdout = so o destino, exit 0. Erro: stderr nomeia a variavel, stdout vazio, exit 2.
import { pathToFileURL } from 'node:url';

export const ENV_TAG = 'ITCH_TAG';
export const ENV_RC = 'ITCH_TARGET_RC';
export const ENV_FINAL = 'ITCH_TARGET_FINAL';
export const PADRAO_TAG_RC = /^v\d+\.\d+\.\d+-rc\.\d+$/;
export const PADRAO_TAG_FINAL = /^v\d+\.\d+\.\d+$/;
export const PADRAO_DESTINO = /^[A-Za-z0-9_-]+\/[A-Za-z0-9_-]+:[A-Za-z0-9_.-]+$/;

function presente(valor) {
  return typeof valor === 'string' && valor !== '';
}

// Retorna { ok: true, destino } ou { ok: false, erro }. Nenhum nome de pagina ou canal fixo aqui.
export function escolherDestino(env) {
  const tag = env[ENV_TAG];
  if (!presente(tag)) return { ok: false, erro: `${ENV_TAG} ausente` };

  let variavel;
  if (PADRAO_TAG_RC.test(tag)) variavel = ENV_RC;
  else if (PADRAO_TAG_FINAL.test(tag)) variavel = ENV_FINAL;
  else return { ok: false, erro: `${ENV_TAG} fora do formato vX.Y.Z ou vX.Y.Z-rc.N: "${tag}"` };

  const destino = env[variavel];
  if (!presente(destino)) return { ok: false, erro: `${variavel} ausente ou vazia` };
  if (!PADRAO_DESTINO.test(destino)) {
    return { ok: false, erro: `${variavel} fora do formato <usuario>/<jogo>:<canal>` };
  }

  const outroNome = variavel === ENV_RC ? ENV_FINAL : ENV_RC;
  const outro = env[outroNome];
  if (presente(outro) && outro.toLowerCase() === destino.toLowerCase()) {
    return { ok: false, erro: `${ENV_RC} e ${ENV_FINAL} iguais (sem diferenca de caixa): destino rc nao pode ser o final` };
  }

  return { ok: true, destino };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const r = escolherDestino(process.env);
  if (r.ok) {
    process.stdout.write(`${r.destino}\n`);
    process.exit(0);
  }
  process.stderr.write(`destino-itch: ${r.erro}\n`);
  process.exit(2);
}
