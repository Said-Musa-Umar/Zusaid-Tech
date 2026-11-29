import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

import { RPC_ERROR_KEYS, describeRpcError, isRpcErrorKey, toUserFacingError } from '../src/errors.ts';

const here = dirname(fileURLToPath(import.meta.url));
const migrationsDir = join(here, '..', '..', '..', 'supabase', 'migrations');

/** Every stable key any migration can raise. */
function keysRaisedByMigrations(): Set<string> {
  const keys = new Set<string>();
  for (const file of readdirSync(migrationsDir).filter((f) => f.endsWith('.sql'))) {
    const sql = readFileSync(join(migrationsDir, file), 'utf8');
    for (const m of sql.matchAll(/message\s*=\s*'([a-z_]+)'(?!\s*\|\|)/g)) keys.add(m[1]);
    // private.raise_for_constraint maps constraint names to keys: `then '<key>'` / `else '<key>'`.
    for (const m of sql.matchAll(/(?:then|else)\s+'([a-z_]+_invalid)'/g)) keys.add(m[1]);
    // profiles_validate raises 'handle_' || <problem>, where problem ∈ handle_problem's results.
    if (sql.includes("message = 'handle_' || v_problem")) {
      keys.add('handle_invalid');
      keys.add('handle_reserved');
    }
  }
  return keys;
}

test('every key the database raises has user-facing copy, and nothing extra', () => {
  assert.deepEqual([...keysRaisedByMigrations()].sort(), [...RPC_ERROR_KEYS].sort());
});

test('every key maps to a non-empty message without technical jargon', () => {
  for (const key of RPC_ERROR_KEYS) {
    const e = describeRpcError(key);
    assert.equal(e.key, key);
    assert.ok(e.message.length > 10, `${key} has a real message`);
    assert.doesNotMatch(e.message, /constraint|relation|violat|null|sql|rpc/i, `${key} copy is plain language`);
  }
});

test('field-level keys point at a form field', () => {
  assert.equal(describeRpcError('handle_taken').field, 'handle');
  assert.equal(describeRpcError('display_name_invalid').field, 'display_name');
  assert.equal(describeRpcError('not_authenticated').field, undefined);
});

test('Supabase/PostgREST error objects with a known key are translated', () => {
  const e = toUserFacingError({ code: '23505', message: 'handle_taken', details: null, hint: null });
  assert.equal(e.key, 'handle_taken');
  assert.equal(e.retryable, false);
});

test('raw database text is never passed through', () => {
  const raw = 'new row for relation "profiles" violates check constraint "profiles_bio_check"';
  const e = toUserFacingError({ code: '23514', message: raw });
  assert.equal(e.key, 'unknown');
  assert.ok(!e.message.includes('profiles'));
});

test('network failures are retryable', () => {
  const e = toUserFacingError(new TypeError('Failed to fetch'));
  assert.equal(e.key, 'network');
  assert.equal(e.retryable, true);
});

test('non-objects and unknown shapes fall back safely', () => {
  for (const v of [undefined, null, 'handle_taken', 42, {}]) {
    assert.equal(toUserFacingError(v).key, 'unknown');
  }
  assert.equal(isRpcErrorKey('handle_taken'), true);
  assert.equal(isRpcErrorKey('HANDLE_TAKEN'), false);
});
