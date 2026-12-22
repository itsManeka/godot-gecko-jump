import { describe, it, beforeEach, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const RAIZ = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const SCRIPT = path.join(RAIZ, '.export-web-post.mjs');

// Trecho sintetico do RingBuffer.send do export web (o index.js real nao e versionado).
const VIEW = 'GodotRuntime.heapSub(HEAPF32,p_out_buf,p_out_size);';
const DECL_CONST = `const buffer=${VIEW}const size`;
const DECL_LET = `let buffer=${VIEW}const size`;
const CHAMADA = 'out_callback(wpos,pending_samples);';
const CORRIGIDA = `${CHAMADA}buffer=${VIEW}/*view-refeita*/`;

function trecho({ decl = DECL_CONST, chamada = CHAMADA } = {}) {
  return (
    '// áudio: fora dos alvos\r\n' +
    `send(port,p_out_buf,p_out_size){${decl}=buffer.length;const wpos=0;${chamada}port.postMessage(size)}\n`
  );
}

let pasta;
const alvo = () => path.join(pasta, 'index.js');
const gravar = (texto) => fs.writeFileSync(alvo(), texto, 'utf8');
const rodar = () => spawnSync(process.execPath, [SCRIPT, pasta], { encoding: 'utf8', timeout: 20_000 });

function assertRecusa(entrada, mensagem) {
  gravar(entrada);
  const r = rodar();
  assert.notEqual(r.status, 0, 'exit 0 com entrada invalida');
  assert.match(r.stderr, mensagem);
  assert.ok(fs.readFileSync(alvo()).equals(Buffer.from(entrada, 'utf8')), 'index.js alterado');
}

beforeEach(() => {
  pasta = fs.mkdtempSync(path.join(os.tmpdir(), 'gecko-export-'));
});
afterEach(() => {
  fs.rmSync(pasta, { recursive: true, force: true });
});

describe('export-web-post', () => {
  it('C5146 alvos 1 e 1: exit 0 e exatamente duas trocas', () => {
    gravar(trecho());
    const r = rodar();
    assert.equal(r.status, 0, r.stderr);
    const saida = fs.readFileSync(alvo());
    const esperado = Buffer.from(trecho({ decl: DECL_LET, chamada: CORRIGIDA }), 'utf8');
    assert.equal(saida.toString('utf8'), esperado.toString('utf8'), 'saida com as duas trocas');
    assert.ok(saida.equals(esperado), 'bytes da saida');
    assert.equal(saida.toString('utf8').split(CHAMADA).length - 1, 1);
    assert.match(r.stdout, /1 correcao/);
  });

  it('C5147 declaracao 0 vezes: falha nomeando a declaracao e nao grava', () => {
    assertRecusa(trecho({ decl: 'const outra=1;const size' }), /declaracao .* 0 vezes/);
  });

  it('C5148 declaracao 2 vezes: falha nomeando a declaracao e nao grava', () => {
    assertRecusa(trecho() + trecho({ chamada: '' }), /declaracao .* 2 vezes/);
  });

  it('C5149 chamada 0 vezes: falha nomeando a chamada e nao grava', () => {
    assertRecusa(trecho({ chamada: '' }), /chamada .* 0 vezes/);
  });

  it('C5150 chamada 2 vezes: falha nomeando a chamada e nao grava', () => {
    assertRecusa(trecho({ chamada: CHAMADA + CHAMADA }), /chamada .* 2 vezes/);
  });

  it('C5151 pasta sem index.js: falha citando index.js e nao cria arquivo', () => {
    const r = rodar();
    assert.notEqual(r.status, 0);
    assert.match(r.stderr, /index\.js nao encontrado/);
    assert.deepEqual(fs.readdirSync(pasta), []);
  });

  it('C5152 segunda execucao: exit 0 e bytes identicos', () => {
    gravar(trecho());
    assert.equal(rodar().status, 0);
    const primeira = fs.readFileSync(alvo());
    const r = rodar();
    assert.equal(r.status, 0, 'exit da segunda execucao');
    assert.ok(fs.readFileSync(alvo()).equals(primeira), 'segunda execucao mudou o arquivo');
    assert.match(r.stdout, /ja corrigido/);
  });

  it('C5153 reatribuicao e marcador com declaracao const: estado parcial falha e nao grava', () => {
    assertRecusa(trecho({ chamada: CORRIGIDA }), /parcial/);
  });

  it('sem a pasta no argumento: falha com o uso', () => {
    const r = spawnSync(process.execPath, [SCRIPT], { encoding: 'utf8', timeout: 20_000 });
    assert.notEqual(r.status, 0);
    assert.match(r.stderr, /uso:/);
  });
});
