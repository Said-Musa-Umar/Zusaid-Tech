import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, statSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { ZU_POSES, ZU_WIDTHS, zuSrc, zuSrcSet, type ZuPose } from '../src/index.ts';

const poses = Object.keys(ZU_POSES) as ZuPose[];

test('every pose ships every width, within the weight budget', () => {
  const budgetKb = { 256: 40, 512: 120, 960: 320 } as const;
  for (const pose of poses) {
    for (const width of ZU_WIDTHS) {
      const file = fileURLToPath(new URL(`../assets/zu-${pose}-${width}.webp`, import.meta.url));
      assert.ok(existsSync(file), `missing ${file}`);
      assert.ok(statSync(file).size <= budgetKb[width] * 1024, `${pose} ${width} is over budget`);
    }
  }
});

test('URLs respect the base path', () => {
  assert.equal(zuSrc('welcome', 512), '/mascot/zu-welcome-512.webp');
  assert.equal(zuSrc('welcome', 256, 'https://cdn.example/z/'), 'https://cdn.example/z/zu-welcome-256.webp');
  assert.equal(zuSrcSet('empty').split(', ').length, ZU_WIDTHS.length);
});
