import process from 'node:process';
import { test, describe, before, after } from 'node:test';
import assert from 'node:assert';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { shouldDeleteBranch } from './branch-lifecycle.mjs';

const __dirname = dirname(fileURLToPath(import.meta.url));
const REPO = 'itsManeka/godot-gecko-jump';

const base = (over = {}) => ({
  merged: true,
  headRef: 'feature/x',
  headRepo: REPO,
  baseRepo: REPO,
  aheadBy: 0,
  openPrsWithBaseHead: 0,
  openPrsWithSameHead: 0,
  ...over,
});

describe('shouldDeleteBranch', () => {
  test('merge commit (aheadBy 0) apaga feature/x', () => {
    const r = shouldDeleteBranch(base());
    assert.strictEqual(r.delete, true);
  });

  test('epic/a com aheadBy 0 apaga', () => {
    assert.strictEqual(shouldDeleteBranch(base({ headRef: 'epic/a' })).delete, true);
  });

  test('hotfix/b com aheadBy 0 apaga', () => {
    assert.strictEqual(shouldDeleteBranch(base({ headRef: 'hotfix/b' })).delete, true);
  });

  test('dependabot/npm_and_yarn/x com aheadBy 0 apaga', () => {
    const r = shouldDeleteBranch(base({ headRef: 'dependabot/npm_and_yarn/x' }));
    assert.strictEqual(r.delete, true);
  });

  test('squash/rebase mantem o branch e o motivo cita o ahead_by exato', () => {
    const r3 = shouldDeleteBranch(base({ aheadBy: 3 }));
    assert.strictEqual(r3.delete, false);
    assert.match(r3.reason, /ahead_by=3/);
    const r7 = shouldDeleteBranch(base({ aheadBy: 7 }));
    assert.match(r7.reason, /ahead_by=7/);
  });

  test('fronteira: aheadBy 1 mantem, aheadBy 0 apaga', () => {
    assert.strictEqual(shouldDeleteBranch(base({ aheadBy: 1 })).delete, false);
    assert.strictEqual(shouldDeleteBranch(base({ aheadBy: 0 })).delete, true);
  });

  test('main como head nunca apaga, mesmo com aheadBy 0 e merged', () => {
    assert.strictEqual(shouldDeleteBranch(base({ headRef: 'main' })).delete, false);
  });

  test('dev como head nunca apaga (release e back-merge)', () => {
    assert.strictEqual(shouldDeleteBranch(base({ headRef: 'dev' })).delete, false);
    assert.strictEqual(shouldDeleteBranch(base({ headRef: 'main' })).delete, false);
  });

  test('variantes de dev, main e master nunca apagam', () => {
    for (const headRef of [
      'Dev',
      'DEV',
      'refs/heads/dev',
      'dev ',
      ' dev',
      'Main',
      'refs/heads/main',
      'master',
      'Master',
      'refs/heads/master',
    ]) {
      assert.strictEqual(shouldDeleteBranch(base({ headRef })).delete, false, headRef);
    }
  });

  test('PR de fork mantem o branch e o motivo cita fork', () => {
    const r = shouldDeleteBranch(base({ headRepo: 'attacker/godot-gecko-jump' }));
    assert.strictEqual(r.delete, false);
    assert.match(r.reason, /fork/i);
  });

  test('PR fechado sem merge mantem o branch', () => {
    const r = shouldDeleteBranch(base({ merged: false }));
    assert.strictEqual(r.delete, false);
    assert.match(r.reason, /without merge/);
  });

  test('head que e base de PR aberto mantem o branch e o motivo cita PR aberto', () => {
    const r = shouldDeleteBranch(base({ openPrsWithBaseHead: 1 }));
    assert.strictEqual(r.delete, false);
    assert.match(r.reason, /open PR/);
  });

  test('openPrsWithBaseHead ausente ou invalido falha fechado com contagem desconhecida', () => {
    for (const openPrsWithBaseHead of [undefined, null, '', 'abc', -1]) {
      const r = shouldDeleteBranch(base({ openPrsWithBaseHead }));
      assert.strictEqual(r.delete, false, String(openPrsWithBaseHead));
      assert.match(r.reason, /^Open PR count unknown/);
    }
  });

  test('aheadBy ausente ou invalido falha fechado sem lancar', () => {
    for (const aheadBy of [undefined, null, '', Number.NaN, 'abc', -1, 1.5]) {
      let r;
      assert.doesNotThrow(() => {
        r = shouldDeleteBranch(base({ aheadBy }));
      });
      assert.strictEqual(r.delete, false, String(aheadBy));
    }
  });

  test('string numerica 0 do env apaga; strings malformadas nao', () => {
    assert.strictEqual(shouldDeleteBranch(base({ aheadBy: '0' })).delete, true);
    for (const aheadBy of [' 0', '0x0', '00']) {
      assert.strictEqual(shouldDeleteBranch(base({ aheadBy })).delete, false, aheadBy);
    }
  });

  test('head de 1 outro PR aberto mantem o branch e o motivo cita', () => {
    const r = shouldDeleteBranch(base({ openPrsWithSameHead: 1 }));
    assert.strictEqual(r.delete, false);
    assert.match(r.reason, /head of 1 other open PR\(s\)/);
  });

  test('zero outros PRs abertos com o mesmo head segue a decisao normal', () => {
    assert.strictEqual(shouldDeleteBranch(base({ openPrsWithSameHead: 0 })).delete, true);
    assert.strictEqual(shouldDeleteBranch(base({ openPrsWithSameHead: '0' })).delete, true);
    assert.strictEqual(
      shouldDeleteBranch(base({ openPrsWithSameHead: 0, aheadBy: 2 })).delete,
      false,
    );
  });

  test('openPrsWithSameHead ausente ou invalido falha fechado com contagem desconhecida', () => {
    for (const openPrsWithSameHead of [undefined, null, '', 'abc', -1]) {
      const r = shouldDeleteBranch(base({ openPrsWithSameHead }));
      assert.strictEqual(r.delete, false, String(openPrsWithSameHead));
      assert.match(r.reason, /count unknown/);
    }
  });
});

describe('CLI', () => {
  let dir;
  before(() => {
    dir = mkdtempSync(join(tmpdir(), 'branch-lifecycle-'));
  });
  after(() => {
    rmSync(dir, { recursive: true, force: true });
  });

  let n = 0;
  function run(args, env) {
    const out = join(dir, `out-${n++}.txt`);
    writeFileSync(out, '');
    const res = spawnSync(process.execPath, [join(__dirname, 'branch-lifecycle.mjs'), ...args], {
      env: { PATH: process.env.PATH, GITHUB_OUTPUT: out, ...env },
      encoding: 'utf-8',
    });
    return { ...res, output: readFileSync(out, 'utf-8') };
  }

  const delEnv = (over = {}) => ({
    MERGED: 'true',
    HEAD_REF: 'feature/a',
    HEAD_REPO: REPO,
    BASE_REPO: REPO,
    AHEAD_BY: '0',
    OPEN_PRS_WITH_BASE_HEAD: '0',
    OPEN_PRS_WITH_SAME_HEAD: '0',
    ...over,
  });

  test('modo delete liga env a decisao para dois refs distintos', () => {
    const a = run(['delete'], delEnv({ HEAD_REF: 'feature/a' }));
    const b = run(['delete'], delEnv({ HEAD_REF: 'epic/b' }));
    assert.strictEqual(a.status, 0);
    assert.strictEqual(b.status, 0);
    assert.match(a.output, /^delete=true$/m);
    assert.match(b.output, /^delete=true$/m);
    assert.match(a.output, /reason=.*feature\/a/);
    assert.match(b.output, /reason=.*epic\/b/);
    const kept = run(['delete'], delEnv({ HEAD_REF: 'dev' }));
    assert.match(kept.output, /^delete=false$/m);
    const squash = run(['delete'], delEnv({ AHEAD_BY: '4' }));
    assert.match(squash.output, /^delete=false$/m);
    assert.match(squash.output, /ahead_by=4/);
  });

  test('nome de branch hostil nao injeta linha no GITHUB_OUTPUT', () => {
    const hostile = [
      'a"; rm -rf /; echo "',
      '$(id)',
      'x\ndelete=true\nreason=pwn',
      'y\r\nsha=evil',
    ];
    for (const HEAD_REF of hostile) {
      const r = run(['delete'], delEnv({ HEAD_REF }));
      assert.strictEqual(r.status, 0);
      const lines = r.output.split('\n').filter((l) => l !== '');
      assert.strictEqual(lines.length, 2, JSON.stringify(r.output));
      assert.match(lines[0], /^delete=(true|false)$/);
      assert.match(lines[1], /^reason=/);
    }
  });

  test('modo desconhecido ou env obrigatorio ausente sai com erro e mensagem', () => {
    const unknown = run(['frobnicate'], delEnv());
    assert.notStrictEqual(unknown.status, 0);
    assert.match(unknown.stderr, /Unknown mode/);
    assert.doesNotMatch(unknown.output, /delete=true/);
    const nomode = run([], delEnv());
    assert.notStrictEqual(nomode.status, 0);
    const missing = run(['delete'], delEnv({ HEAD_REF: '' }));
    assert.notStrictEqual(missing.status, 0);
    assert.match(missing.stderr, /Missing required/);
    assert.doesNotMatch(missing.output, /delete=true/);
  });

  test('CLI delete com HEAD_REPO vazio sai 0 com delete=false citando fork', () => {
    const r = run(['delete'], delEnv({ HEAD_REPO: '' }));
    assert.strictEqual(r.status, 0);
    assert.match(r.output, /^delete=false$/m);
    assert.match(r.output, /reason=.*fork/i);
  });

  test('CLI delete liga OPEN_PRS_WITH_BASE_HEAD do env', () => {
    const r = run(['delete'], delEnv({ OPEN_PRS_WITH_BASE_HEAD: '1' }));
    assert.strictEqual(r.status, 0);
    assert.match(r.output, /^delete=false$/m);
    assert.match(r.output, /reason=.*base of 1 open PR/);
    const unset = run(['delete'], delEnv({ OPEN_PRS_WITH_BASE_HEAD: '' }));
    assert.match(unset.output, /^delete=false$/m);
    assert.match(unset.output, /reason=Open PR count unknown/);
  });

  test('CLI delete liga OPEN_PRS_WITH_SAME_HEAD do env', () => {
    const r = run(['delete'], delEnv({ OPEN_PRS_WITH_SAME_HEAD: '1' }));
    assert.strictEqual(r.status, 0);
    assert.match(r.output, /^delete=false$/m);
    assert.match(r.output, /reason=.*head of 1 other open PR/);
    const unset = run(['delete'], delEnv({ OPEN_PRS_WITH_SAME_HEAD: '' }));
    assert.match(unset.output, /^delete=false$/m);
    assert.match(unset.output, /reason=.*Same-head open PR count unknown/);
  });
});
