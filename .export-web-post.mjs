// Uso: node .export-web-post.mjs <pasta do export web>
// Corrige <pasta>/index.js: o RingBuffer.send do audio do Godot web guarda uma view do heap, chama out_callback
// (entra no wasm) e usa a view; se o heap crescer no callback, ela fica destacada. A view passa a `let` e e
// refeita logo depois da chamada. Exit 0 = corrigido agora ou ja corrigido; outro = o export nao pode ser usado.
import { readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';

const VIEW = 'GodotRuntime.heapSub(HEAPF32,p_out_buf,p_out_size);';
const DECL_CONST = `const buffer=${VIEW}const size`;
const DECL_LET = `let buffer=${VIEW}const size`;
const CHAMADA = 'out_callback(wpos,pending_samples);';
const REFEITA = `buffer=${VIEW}`;
const MARCA = '/*view-refeita*/';
const CORRIGIDA = CHAMADA + REFEITA + MARCA;

const vezes = (texto, trecho) => texto.split(trecho).length - 1;

function falhar(mensagem) {
  process.stderr.write(`export-web-post: ${mensagem}\n`);
  process.exit(1);
}

const pasta = process.argv[2];
if (!pasta) falhar('uso: node .export-web-post.mjs <pasta do export web>');
const alvo = path.join(pasta, 'index.js');

let texto;
try {
  // latin1 devolve os mesmos bytes na escrita; os alvos sao ASCII.
  texto = readFileSync(alvo, 'latin1');
} catch (erro) {
  if (erro.code !== 'ENOENT') throw erro;
  falhar(`index.js nao encontrado em ${pasta}`);
}

const declaracoes = vezes(texto, DECL_CONST);
const chamadas = vezes(texto, CHAMADA);
const jaCorrigido =
  declaracoes === 0 && chamadas === 1 && vezes(texto, DECL_LET) === 1 && vezes(texto, CORRIGIDA) === 1;

if (jaCorrigido) {
  process.stdout.write(`export-web-post: ${alvo} ja corrigido\n`);
} else {
  const parcial = texto.includes(MARCA) || texto.includes(CHAMADA + REFEITA);
  if (parcial) falhar(`correcao parcial em ${alvo} (declaracao e reatribuicao nao conferem); exporte de novo`);
  if (declaracoes !== 1) falhar(`declaracao "${DECL_CONST}" casou ${declaracoes} vezes em ${alvo} (esperado 1)`);
  if (chamadas !== 1) falhar(`chamada "${CHAMADA}" casou ${chamadas} vezes em ${alvo} (esperado 1)`);
  writeFileSync(alvo, texto.replace(DECL_CONST, DECL_LET).replace(CHAMADA, CORRIGIDA), 'latin1');
  process.stdout.write(`export-web-post: 1 correcao em ${alvo}\n`);
}
