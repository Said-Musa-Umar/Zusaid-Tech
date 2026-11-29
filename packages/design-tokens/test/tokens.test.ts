import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

import { contrastRatio, relativeLuminance } from '../src/contrast.ts';
import { buildCss } from '../src/css.ts';
import { palette, themes } from '../src/tokens.ts';
import type { ColorTheme } from '../src/tokens.ts';

const here = dirname(fileURLToPath(import.meta.url));

test('contrast maths matches WCAG reference values', () => {
  assert.equal(contrastRatio('#000000', '#FFFFFF'), 21);
  assert.equal(contrastRatio('#777777', '#777777'), 1);
  assert.ok(Math.abs(contrastRatio('#767676', '#FFFFFF') - 4.54) < 0.01);
  assert.throws(() => relativeLuminance('lime'));
});

test('brand anchors match the official logo', () => {
  assert.equal(palette.ink[950], '#03181B');
  assert.equal(palette.lime[400], '#DDF773');
});

type Role = keyof ColorTheme;
/** [foreground, background(s), minimum ratio, why] */
const requirements: [Role, Role[], number, string][] = [
  ['text', ['bg', 'surface', 'surfaceRaised', 'surfaceHover'], 7, 'body text, WCAG AAA'],
  ['textMuted', ['bg', 'surface', 'surfaceRaised', 'surfaceHover'], 4.5, 'secondary text, WCAG AA'],
  ['textOnAccent', ['accent', 'accentHover'], 7, 'label on primary button'],
  ['accentText', ['bg', 'surface', 'surfaceRaised'], 4.5, 'links, WCAG AA'],
  ['danger', ['bg', 'surface'], 4.5, 'error text, WCAG AA'],
  ['success', ['bg', 'surface'], 4.5, 'success text, WCAG AA'],
  ['warning', ['bg', 'surface'], 4.5, 'warning text, WCAG AA'],
  ['borderStrong', ['bg', 'surface'], 3, 'control outlines, WCAG 1.4.11'],
  ['focus', ['bg', 'surface', 'surfaceRaised'], 3, 'focus indicator, WCAG 2.4.13'],
];

for (const [name, theme] of Object.entries(themes)) {
  test(`${name} theme meets contrast requirements`, () => {
    for (const [fg, bgs, min, why] of requirements) {
      for (const bg of bgs) {
        const ratio = contrastRatio(theme[fg], theme[bg]);
        assert.ok(ratio >= min, `${name}: ${fg} ${theme[fg]} on ${bg} ${theme[bg]} = ${ratio.toFixed(2)} (< ${min}, ${why})`);
      }
    }
  });
}

test('lime is never used as text on a light background', () => {
  assert.ok(contrastRatio(palette.lime[400], themes.light.bg) < 4.5, 'premise: lime fails on paper');
  assert.notEqual(themes.light.accentText, palette.lime[400]);
  assert.notEqual(themes.light.textMuted, palette.lime[400]);
});

test('every theme defines every role', () => {
  assert.deepEqual(Object.keys(themes.light).sort(), Object.keys(themes.dark).sort());
});

test('tokens.css is up to date (run `npm run tokens:build`)', () => {
  const committed = readFileSync(join(here, '..', 'tokens.css'), 'utf8');
  assert.equal(committed, buildCss());
});

test('tokens.css honours explicit theme choice and reduced motion', () => {
  const css = buildCss();
  assert.match(css, /:root\[data-theme='dark'\]/);
  assert.match(css, /:root:not\(\[data-theme='light'\]\)/);
  assert.match(css, /prefers-reduced-motion: reduce[\s\S]*--duration-base: 0ms/);
});
