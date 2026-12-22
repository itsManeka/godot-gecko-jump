#!/usr/bin/env node
/* global console */

/**
 * Decisao de limpeza do branch head de PR mergeado (workflow delete-merged-branch).
 * So decide; chamadas a API ficam no workflow. Dados entram so via env (nunca em shell).
 *
 * Usage (CLI):
 *   MERGED=true HEAD_REF=feature/x HEAD_REPO=o/r BASE_REPO=o/r AHEAD_BY=0 \
 *     OPEN_PRS_WITH_BASE_HEAD=0 OPEN_PRS_WITH_SAME_HEAD=0 node .github/scripts/branch-lifecycle.mjs delete
 *     -> GITHUB_OUTPUT: delete=true|false, reason=... (HEAD_REPO vazio = fork apagado: keep, exit 0)
 *
 * Exports (API):
 *   shouldDeleteBranch({ merged, headRef, headRepo, baseRepo, aheadBy, openPrsWithBaseHead,
 *     openPrsWithSameHead }) => { delete, reason }
 */

import process from 'node:process';
import { appendFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const PROTECTED_BRANCHES = new Set(['main', 'dev', 'master']);

/**
 * Parse estrito de inteiro nao negativo: number inteiro ou string decimal canonica ("0", "12").
 * @param {unknown} value
 * @returns {number | null} null quando invalido
 */
function parseCount(value) {
  if (typeof value === 'number') {
    return Number.isSafeInteger(value) && value >= 0 ? value : null;
  }
  if (typeof value === 'string' && /^(0|[1-9]\d*)$/.test(value)) {
    const n = Number(value);
    return Number.isSafeInteger(n) ? n : null;
  }
  return null;
}

/** @param {unknown} value */
function isMerged(value) {
  return value === true || value === 'true';
}

/** Remove quebras de linha para o valor caber em uma linha de GITHUB_OUTPUT. */
function oneLine(value) {
  return String(value).replace(/[\r\n]+/g, ' ');
}

/**
 * Nome normalizado so para a checagem de protecao (Dev, refs/heads/dev, "dev " valem dev).
 * @param {string} ref
 */
function protectedName(ref) {
  return ref
    .trim()
    .toLowerCase()
    .replace(/^(refs\/heads\/)+/, '');
}

/**
 * Decide se o head de um PR mergeado deve ser apagado. Fail closed em qualquer duvida.
 * @param {Object} input
 * @param {boolean|string} input.merged
 * @param {string} input.headRef
 * @param {string} input.headRepo
 * @param {string} input.baseRepo
 * @param {number|string} input.aheadBy - ahead_by de compare/{base}...{head}; ausente = invalido
 * @param {number|string} input.openPrsWithBaseHead - PRs abertos que usam o head como base
 * @param {number|string} input.openPrsWithSameHead - PRs abertos com o mesmo head (apagar os fecharia)
 * @returns {{ delete: boolean, reason: string }}
 */
export function shouldDeleteBranch({
  merged,
  headRef,
  headRepo,
  baseRepo,
  aheadBy,
  openPrsWithBaseHead,
  openPrsWithSameHead,
} = {}) {
  if (!isMerged(merged)) {
    return { delete: false, reason: 'PR closed without merge: nothing to do' };
  }
  if (typeof headRef !== 'string' || headRef.trim() === '') {
    return { delete: false, reason: 'Missing head ref: keeping branch' };
  }
  const ref = oneLine(headRef);
  if (PROTECTED_BRANCHES.has(protectedName(headRef))) {
    return { delete: false, reason: `Head '${ref}' is a protected branch: keeping it` };
  }
  if (!headRepo || !baseRepo || headRepo !== baseRepo) {
    return { delete: false, reason: `Head '${ref}' is from a fork or unknown repo: keeping it` };
  }
  const openPrs = parseCount(openPrsWithBaseHead);
  if (openPrs === null) {
    return { delete: false, reason: `Open PR count unknown for '${ref}': keeping it` };
  }
  if (openPrs > 0) {
    return {
      delete: false,
      reason: `Head '${ref}' is the base of ${openPrs} open PR(s): keeping it`,
    };
  }
  const samePrs = parseCount(openPrsWithSameHead);
  if (samePrs === null) {
    return { delete: false, reason: `Same-head open PR count unknown for '${ref}': keeping it` };
  }
  if (samePrs > 0) {
    return {
      delete: false,
      reason: `Head '${ref}' is the head of ${samePrs} other open PR(s): keeping it`,
    };
  }
  const ahead = parseCount(aheadBy);
  if (ahead === null) {
    return { delete: false, reason: `ahead_by unknown for '${ref}': keeping it` };
  }
  if (ahead > 0) {
    return { delete: false, reason: `ahead_by=${ahead} for '${ref}': keeping it` };
  }
  return { delete: true, reason: `Merged and ahead_by=0: deleting '${ref}'` };
}

function writeOutput(lines) {
  const text = lines.map(([k, v]) => `${k}=${oneLine(v)}`).join('\n') + '\n';
  if (process.env.GITHUB_OUTPUT) {
    appendFileSync(process.env.GITHUB_OUTPUT, text);
  } else {
    process.stdout.write(text);
  }
}

function fail(message) {
  console.error(message);
  process.exit(1);
}

function runCli(mode) {
  if (mode !== 'delete') {
    fail(`Unknown mode: ${oneLine(mode ?? '')}. Use 'delete'`);
  }
  const env = process.env;
  // HEAD_REPO vazio (fork apagado) nao e erro: a decisao faz fail closed (keep)
  const required = ['MERGED', 'HEAD_REF', 'BASE_REPO'];
  const missing = required.filter((k) => !env[k]);
  if (missing.length > 0) {
    fail(`Missing required environment variables: ${missing.join(', ')}`);
  }
  const result = shouldDeleteBranch({
    merged: env.MERGED,
    headRef: env.HEAD_REF,
    headRepo: env.HEAD_REPO,
    baseRepo: env.BASE_REPO,
    aheadBy: env.AHEAD_BY,
    openPrsWithBaseHead: env.OPEN_PRS_WITH_BASE_HEAD,
    openPrsWithSameHead: env.OPEN_PRS_WITH_SAME_HEAD,
  });
  writeOutput([
    ['delete', result.delete ? 'true' : 'false'],
    ['reason', result.reason],
  ]);
}

if (process.argv[1] && pathToFileURL(process.argv[1]).href === import.meta.url) {
  runCli(process.argv[2]);
}
