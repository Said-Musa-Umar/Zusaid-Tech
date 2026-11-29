import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

import { RESERVED_HANDLES, handleProblem, normalizeHandle, precheckHandle } from '../src/handles.ts';

const here = dirname(fileURLToPath(import.meta.url));
const repoRoot = join(here, '..', '..', '..');

interface HandleCase {
  input: string;
  normalized: string;
  expect: 'available' | 'invalid' | 'reserved';
}

const cases: HandleCase[] = JSON.parse(readFileSync(join(here, 'fixtures', 'handle-cases.json'), 'utf8'));

test('fixture: normalisation matches lower(btrim(x))', () => {
  for (const c of cases) {
    assert.equal(normalizeHandle(c.input), c.normalized, `normalise ${JSON.stringify(c.input)}`);
  }
});

test('fixture: rules give the same verdict as private.handle_problem', () => {
  for (const c of cases) {
    const verdict = handleProblem(c.normalized) ?? 'available';
    assert.equal(verdict, c.expect, `verdict for ${JSON.stringify(c.input)}`);
    assert.equal(precheckHandle(c.input) ?? 'available', c.expect, `precheck for ${JSON.stringify(c.input)}`);
  }
});

test('null and undefined are invalid', () => {
  assert.equal(handleProblem(null), 'invalid');
  assert.equal(handleProblem(undefined), 'invalid');
});

test('reserved list equals the one seeded by the database migration', () => {
  const sql = readFileSync(join(repoRoot, 'supabase', 'migrations', '20261129000200_identity_profiles.sql'), 'utf8');
  const block = sql.match(/insert into private\.reserved_handles \(handle\) values([\s\S]*?);/);
  assert.ok(block, 'reserved_handles seed block found in migration');
  const fromSql = new Set([...block[1].matchAll(/\('([a-z0-9_]+)'\)/g)].map((m) => m[1]));
  assert.deepEqual([...RESERVED_HANDLES].sort(), [...fromSql].sort());
});
