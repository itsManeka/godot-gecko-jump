// Testes do destino-itch.mjs. Executa o script como processo com env explicito (sem herdar ITCH_*).
import { spawnSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, it } from 'node:test';
import assert from 'node:assert/strict';

const SCRIPT = path.join(path.dirname(fileURLToPath(import.meta.url)), 'destino-itch.mjs');
const RC = 'alfa/beta-rc:web';
const FINAL = 'gama/delta:web';

function rodar(env) {
  const r = spawnSync(process.execPath, [SCRIPT], { env, encoding: 'utf8' });
  return { status: r.status, stdout: r.stdout, stderr: r.stderr };
}

function ambiente(tag, extra = {}) {
  return { ITCH_TAG: tag, ITCH_TARGET_RC: RC, ITCH_TARGET_FINAL: FINAL, ...extra };
}

describe('destino-itch', () => {
  it('C5367 tag rc com os dois destinos validos devolve o destino rc', () => {
    const r = rodar(ambiente('v1.2.3-rc.4'));
    assert.equal(r.status, 0);
    assert.equal(r.stdout, `${RC}\n`);
  });

  it('C5368 tag final com os dois destinos validos devolve o destino final', () => {
    const r = rodar(ambiente('v1.2.3'));
    assert.equal(r.status, 0);
    assert.equal(r.stdout, `${FINAL}\n`);
  });

  it('C5369 tag rc sem hifen (v1.0.0rc1) sai 2 com stdout vazio, nunca o destino final', () => {
    const r = rodar(ambiente('v1.0.0rc1'));
    assert.equal(r.status, 2);
    assert.equal(r.stdout, '');
  });

  it('C5370 tag com sufixo beta (v1.0.0-beta) sai 2 com stdout vazio', () => {
    const r = rodar(ambiente('v1.0.0-beta'));
    assert.equal(r.status, 2);
    assert.equal(r.stdout, '');
  });

  it('C5371 tag so com major (v1) sai 2 com stdout vazio', () => {
    const r = rodar(ambiente('v1'));
    assert.equal(r.status, 2);
    assert.equal(r.stdout, '');
  });

  it('C5372 tag com sobra depois de prefixo valido (v1.0.0-rc.1-x) sai 2 com stdout vazio', () => {
    const r = rodar(ambiente('v1.0.0-rc.1-x'));
    assert.equal(r.status, 2);
    assert.equal(r.stdout, '');
  });

  it('C5373 tag com sobra antes (xv1.0.0) sai 2 com stdout vazio', () => {
    const r = rodar(ambiente('xv1.0.0'));
    assert.equal(r.status, 2);
    assert.equal(r.stdout, '');
  });

  it('C5374 ITCH_TAG ausente sai 2 e o stderr cita ITCH_TAG', () => {
    const r = rodar({ ITCH_TARGET_RC: RC, ITCH_TARGET_FINAL: FINAL });
    assert.equal(r.status, 2);
    assert.match(r.stderr, /ITCH_TAG/);
  });

  it('C5375 tag rc sem ITCH_TARGET_RC sai 2, cita a variavel e nao cai no destino final', () => {
    const r = rodar({ ITCH_TAG: 'v1.0.0-rc.1', ITCH_TARGET_FINAL: FINAL });
    assert.equal(r.status, 2);
    assert.match(r.stderr, /ITCH_TARGET_RC ausente/);
    assert.equal(r.stdout, '');
  });

  it('C5376 tag final sem ITCH_TARGET_FINAL sai 2 e o stderr cita ITCH_TARGET_FINAL', () => {
    const r = rodar({ ITCH_TAG: 'v1.0.0', ITCH_TARGET_RC: RC });
    assert.equal(r.status, 2);
    assert.match(r.stderr, /ITCH_TARGET_FINAL ausente/);
  });

  it('C5377 destino escolhido vazio sai 2 citando a variavel', () => {
    const r = rodar(ambiente('v1.0.0-rc.1', { ITCH_TARGET_RC: '' }));
    assert.equal(r.status, 2);
    assert.match(r.stderr, /ITCH_TARGET_RC ausente ou vazia/);
  });

  it('C5378 destino escolhido sem canal (alfa/beta) sai 2 citando a variavel', () => {
    const r = rodar(ambiente('v1.0.0', { ITCH_TARGET_FINAL: 'alfa/beta' }));
    assert.equal(r.status, 2);
    assert.match(r.stderr, /ITCH_TARGET_FINAL/);
  });

  it('C5379 destino escolhido com texto sobrando (alfa/beta:web --hidden) sai 2 citando a variavel', () => {
    const r = rodar(ambiente('v1.0.0-rc.1', { ITCH_TARGET_RC: 'alfa/beta:web --hidden' }));
    assert.equal(r.status, 2);
    assert.match(r.stderr, /ITCH_TARGET_RC/);
  });

  it('C5380 destinos rc e final iguais a menos da caixa sai 2 na tag rc', () => {
    const r = rodar({ ITCH_TAG: 'v1.0.0-rc.1', ITCH_TARGET_RC: 'Alfa/Beta:web', ITCH_TARGET_FINAL: 'alfa/beta:web' });
    assert.equal(r.status, 2);
    assert.equal(r.stdout, '');
  });

  it('C5381 tag final com destino rc igual ao final sai 2 (a trava nao vale so para rc)', () => {
    const r = rodar({ ITCH_TAG: 'v1.0.0', ITCH_TARGET_RC: FINAL, ITCH_TARGET_FINAL: FINAL });
    assert.equal(r.status, 2);
    assert.equal(r.stdout, '');
  });

  it('C5382 tag final sem ITCH_TARGET_RC e com destino final valido sai 0 (comparacao so com as duas)', () => {
    const r = rodar({ ITCH_TAG: 'v1.0.0', ITCH_TARGET_FINAL: FINAL });
    assert.equal(r.status, 0);
    assert.equal(r.stdout, `${FINAL}\n`);
  });

  it('C5383 mesmo usuario/jogo com canais diferentes sai 0 na tag rc', () => {
    const r = rodar({ ITCH_TAG: 'v1.0.0-rc.1', ITCH_TARGET_RC: 'alfa/beta:web-rc', ITCH_TARGET_FINAL: 'alfa/beta:web' });
    assert.equal(r.status, 0);
    assert.equal(r.stdout, 'alfa/beta:web-rc\n');
  });
});
