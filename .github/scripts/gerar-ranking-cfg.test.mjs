import { describe, it, beforeEach, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const SCRIPT = path.join(path.dirname(fileURLToPath(import.meta.url)), 'gerar-ranking-cfg.mjs');
const CHAVE = 'AIzaSyFAKE0123456789abcdefghijklmnopqrs'; // ficticia: AIza + 35
// Mesmos padroes de linha que scripts/RankingConfigJogo.gd aplica (PADRAO_SECAO / PADRAO_VALOR).
const RE_SECAO = /^\[[a-z_]+\]$/;
const RE_VALOR = /^[a-z_]+=("[^"\\]*"|-?[0-9][0-9.e+-]*)$/;

let raiz;
let fora;

function rodar(args, env = {}) {
  const base = { ...process.env };
  delete base.GECKO_FIREBASE_API_KEY;
  delete base.GECKO_GOOGLE_WEB_CLIENT_ID;
  const r = spawnSync(process.execPath, [SCRIPT, `--root=${raiz}`, ...args], {
    encoding: 'utf8',
    env: { ...base, ...env },
    timeout: 20_000,
  });
  return { code: r.status, out: r.stdout, err: r.stderr };
}

beforeEach(() => {
  raiz = fs.mkdtempSync(path.join(os.tmpdir(), 'gecko-raiz-'));
  fora = fs.mkdtempSync(path.join(os.tmpdir(), 'gecko-fora-'));
});
afterEach(() => {
  fs.rmSync(raiz, { recursive: true, force: true });
  fs.rmSync(fora, { recursive: true, force: true });
});

describe('gerar-ranking-cfg', () => {
  it('chave ficticia valida gera cfg de prod aceito pelo RankingConfigJogo', () => {
    assert.equal(CHAVE.length, 39);
    const r = rodar([], { GECKO_FIREBASE_API_KEY: CHAVE });
    assert.equal(r.code, 0);
    const texto = fs.readFileSync(path.join(raiz, 'ranking_local.cfg'), 'utf8');
    assert.equal(
      texto,
      `[ranking]\nambiente="prod"\napi_base_url="https://chumgames-prod.web.app/api"\nfirebase_api_key="${CHAVE}"\n`,
    );
    for (const linha of texto.split('\n').filter((l) => l.trim() !== '')) {
      assert.ok(RE_SECAO.test(linha) || RE_VALOR.test(linha), `linha mal formada: ${linha.slice(0, 20)}`);
    }
    const url = new URL('https://chumgames-prod.web.app/api');
    assert.equal(url.protocol, 'https:');
    assert.equal(url.hostname, 'chumgames-prod.web.app');
    assert.equal(url.username, '');
  });

  it('chave ausente falha sem criar arquivo e sem eco da chave', () => {
    const r = rodar([]);
    assert.notEqual(r.code, 0);
    assert.match(r.err, /ausente/);
    assert.ok(!fs.existsSync(path.join(raiz, 'ranking_local.cfg')));
    assert.ok(!(r.out + r.err).includes(CHAVE));
  });

  it('chave vazia falha com mensagem clara e nenhum arquivo criado', () => {
    for (const vazia of ['', '   ']) {
      const r = rodar([], { GECKO_FIREBASE_API_KEY: vazia });
      assert.notEqual(r.code, 0);
      assert.match(r.err, /vazia/);
      assert.ok(!fs.existsSync(path.join(raiz, 'ranking_local.cfg')));
    }
  });

  it('chave malformada falha sem imprimir o valor', () => {
    const malformadas = ['XIzaSyFAKE0123456789abcdefghijklmnopqrs', `${CHAVE}extra`, 'AIzaCURTA', `${CHAVE.slice(0, 38)}"`];
    for (const ruim of malformadas) {
      const r = rodar([], { GECKO_FIREBASE_API_KEY: ruim });
      assert.notEqual(r.code, 0);
      assert.match(r.err, /formato/);
      assert.ok(!(r.out + r.err).includes(ruim));
      assert.ok(!fs.existsSync(path.join(raiz, 'ranking_local.cfg')));
    }
  });

  it('cfg existente sem --force fica intacto e com --force e sobrescrito', () => {
    const alvo = path.join(raiz, 'ranking_local.cfg');
    const original = Buffer.from('[ranking]\r\nambiente="dev"\r\nfirebase_api_key="dono"\r\n');
    fs.writeFileSync(alvo, original);
    const r = rodar([], { GECKO_FIREBASE_API_KEY: CHAVE });
    assert.notEqual(r.code, 0);
    assert.match(r.err, /--force/);
    assert.ok(fs.readFileSync(alvo).equals(original));
    assert.ok(!(r.out + r.err).includes(CHAVE));
    const f = rodar(['--force'], { GECKO_FIREBASE_API_KEY: CHAVE });
    assert.equal(f.code, 0);
    assert.match(fs.readFileSync(alvo, 'utf8'), /ambiente="prod"/);
  });

  it('caminho de saida fora da raiz falha e nada e escrito fora', () => {
    const alvoFora = path.join(fora, 'x.cfg');
    const relativo = path.relative(raiz, alvoFora);
    for (const out of ['../escapou.cfg', relativo, alvoFora]) {
      const r = rodar([`--out=${out}`], { GECKO_FIREBASE_API_KEY: CHAVE });
      assert.notEqual(r.code, 0, out);
      assert.match(r.err, /fora da raiz/);
    }
    assert.ok(!fs.existsSync(alvoFora));
    assert.ok(!fs.existsSync(path.join(path.dirname(raiz), 'escapou.cfg')));
    assert.deepEqual(fs.readdirSync(raiz), []);
  });

  it('saida com a/../../x (normaliza para fora) falha e nada e escrito fora', () => {
    const r = rodar([`--out=a/../../${path.basename(fora)}-x.cfg`], { GECKO_FIREBASE_API_KEY: CHAVE });
    assert.notEqual(r.code, 0);
    assert.match(r.err, /fora da raiz/);
    assert.ok(!fs.existsSync(path.join(path.dirname(raiz), `${path.basename(fora)}-x.cfg`)));
    assert.deepEqual(fs.readdirSync(raiz), []);
  });

  it('--out= vazio (aponta a propria raiz) falha sem escrever', () => {
    const r = rodar(['--out='], { GECKO_FIREBASE_API_KEY: CHAVE });
    assert.notEqual(r.code, 0);
    assert.match(r.err, /fora da raiz/);
    assert.deepEqual(fs.readdirSync(raiz), []);
  });

  it('diretorio-link dentro da raiz apontando para fora falha e nada e escrito fora', () => {
    fs.symlinkSync(fora, path.join(raiz, 'link'), 'junction');
    for (const out of ['link/x.cfg', 'link/sub/x.cfg']) {
      const r = rodar([`--out=${out}`], { GECKO_FIREBASE_API_KEY: CHAVE });
      assert.notEqual(r.code, 0, out);
      assert.match(r.err, /fora da raiz/);
      assert.ok(!(r.out + r.err).includes(CHAVE));
    }
    assert.deepEqual(fs.readdirSync(fora), []);
  });

  it('cfg existente que e link para arquivo fora da raiz falha com --force e o de fora fica intacto', (t) => {
    const alvoFora = path.join(fora, 'dono.cfg');
    fs.writeFileSync(alvoFora, 'original');
    try {
      fs.symlinkSync(alvoFora, path.join(raiz, 'ranking_local.cfg'), 'file');
    } catch (e) {
      if (e.code !== 'EPERM') throw e;
      t.skip('symlink de arquivo exige privilegio neste Windows (EPERM)');
      return;
    }
    const r = rodar(['--force'], { GECKO_FIREBASE_API_KEY: CHAVE });
    assert.notEqual(r.code, 0);
    assert.match(r.err, /fora da raiz/);
    assert.equal(fs.readFileSync(alvoFora, 'utf8'), 'original');
  });

  it('--key-file com 2 KiB e recusado sem ler nem criar arquivo', () => {
    const arq = path.join(fora, 'grande.txt');
    fs.writeFileSync(arq, `${CHAVE}${' '.repeat(2048)}`);
    const r = rodar([`--key-file=${arq}`]);
    assert.notEqual(r.code, 0);
    assert.match(r.err, /1024 bytes/);
    assert.ok(!(r.out + r.err).includes(CHAVE));
    assert.deepEqual(fs.readdirSync(raiz), []);
  });

  it('--key-file que nao e arquivo regular e recusado sem criar arquivo', () => {
    const r = rodar([`--key-file=${fora}`]);
    assert.notEqual(r.code, 0);
    assert.match(r.err, /arquivo regular/);
    assert.deepEqual(fs.readdirSync(raiz), []);
  });

  it('execucao bem-sucedida imprime so o ambiente gerado, nunca a chave', () => {
    const r = rodar([], { GECKO_FIREBASE_API_KEY: CHAVE });
    assert.equal(r.code, 0);
    assert.equal(r.out, 'ambiente gerado: prod\n');
    assert.equal(r.err, '');
    assert.ok(!(r.out + r.err).includes(CHAVE));
  });

  it('GECKO_GOOGLE_WEB_CLIENT_ID ausente ou vazio gera o mesmo cfg de antes, byte a byte', () => {
    const esperado = `[ranking]\nambiente="prod"\napi_base_url="https://chumgames-prod.web.app/api"\nfirebase_api_key="${CHAVE}"\n`;
    for (const env of [{}, { GECKO_GOOGLE_WEB_CLIENT_ID: '' }, { GECKO_GOOGLE_WEB_CLIENT_ID: '  ' }]) {
      const r = rodar(['--force'], { GECKO_FIREBASE_API_KEY: CHAVE, ...env });
      assert.equal(r.code, 0);
      assert.equal(fs.readFileSync(path.join(raiz, 'ranking_local.cfg'), 'utf8'), esperado);
    }
  });

  it('GECKO_GOOGLE_WEB_CLIENT_ID valido (ficticio) entra no cfg e continua bem formado', () => {
    const id = '123456789012-abcdef0123456789.apps.googleusercontent.com';
    const r = rodar([], { GECKO_FIREBASE_API_KEY: CHAVE, GECKO_GOOGLE_WEB_CLIENT_ID: id });
    assert.equal(r.code, 0);
    const texto = fs.readFileSync(path.join(raiz, 'ranking_local.cfg'), 'utf8');
    assert.ok(texto.endsWith(`google_web_client_id="${id}"\n`));
    for (const linha of texto.split('\n').filter((l) => l.trim() !== '')) {
      assert.ok(RE_SECAO.test(linha) || RE_VALOR.test(linha), `linha mal formada: ${linha.slice(0, 20)}`);
    }
    assert.ok(!(r.out + r.err).includes(id));
  });

  it('GECKO_GOOGLE_WEB_CLIENT_ID fora do formato falha com exit 2 sem imprimir o valor nem criar arquivo', () => {
    for (const ruim of ['abc', '123-abc.apps.googleusercontent.com.evil', '123-ABC.apps.googleusercontent.com', 'x"y']) {
      const r = rodar([], { GECKO_FIREBASE_API_KEY: CHAVE, GECKO_GOOGLE_WEB_CLIENT_ID: ruim });
      assert.equal(r.code, 2);
      assert.match(r.err, /GECKO_GOOGLE_WEB_CLIENT_ID fora do formato/);
      assert.ok(!(r.out + r.err).includes(ruim));
      assert.ok(!fs.existsSync(path.join(raiz, 'ranking_local.cfg')));
    }
  });

  it('le a chave de --key-file', () => {
    const arq = path.join(fora, 'chave.txt');
    fs.writeFileSync(arq, `${CHAVE}\n`);
    const r = rodar([`--key-file=${arq}`]);
    assert.equal(r.code, 0);
    assert.match(fs.readFileSync(path.join(raiz, 'ranking_local.cfg'), 'utf8'), new RegExp(CHAVE));
  });
});
