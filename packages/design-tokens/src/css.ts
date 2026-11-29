import { breakpoints, motion, radius, shadow, space, themes, typography, zIndex } from './tokens.ts';
import type { ColorTheme } from './tokens.ts';

const kebab = (s: string): string => s.replace(/[A-Z]/g, (c) => `-${c.toLowerCase()}`);

function colorVars(theme: ColorTheme, indent: string): string {
  return (Object.entries(theme) as [string, string][])
    .map(([k, v]) => `${indent}--color-${kebab(k)}: ${v};`)
    .join('\n');
}

function shadowVars(set: Record<string, string>, indent: string): string {
  return Object.entries(set).map(([k, v]) => `${indent}--shadow-${k}: ${v};`).join('\n');
}

/**
 * Builds tokens.css. Theme resolution:
 *   1. data-theme="light" | "dark" on <html> (explicit user choice) wins;
 *   2. otherwise the OS preference (prefers-color-scheme) decides.
 */
export function buildCss(): string {
  const i = '  ';
  const ii = '    ';
  const statics = [
    `${i}--font-sans: ${typography.family.sans};`,
    `${i}--font-mono: ${typography.family.mono};`,
    ...Object.entries(typography.size).flatMap(([k, [size, lh]]) => [
      `${i}--text-${k}: ${size};`,
      `${i}--leading-${k}: ${lh};`,
    ]),
    ...Object.entries(typography.weight).map(([k, v]) => `${i}--weight-${k}: ${v};`),
    ...Object.entries(typography.tracking).map(([k, v]) => `${i}--tracking-${k}: ${v};`),
    ...Object.entries(space).map(([k, v]) => `${i}--space-${k}: ${v};`),
    ...Object.entries(radius).map(([k, v]) => `${i}--radius-${k}: ${v};`),
    ...Object.entries(motion.duration).map(([k, v]) => `${i}--duration-${k}: ${v};`),
    ...Object.entries(motion.easing).map(([k, v]) => `${i}--ease-${k}: ${v};`),
    ...Object.entries(zIndex).map(([k, v]) => `${i}--z-${k}: ${v};`),
  ].join('\n');

  return `/* Zusaid design tokens: generated from packages/design-tokens/src/tokens.ts. Do not edit. */
/* Breakpoints (min-width): ${Object.entries(breakpoints).map(([k, v]) => `${k} ${v}`).join(', ')} */

:root {
${statics}
${i}color-scheme: light;
${colorVars(themes.light, i)}
${shadowVars(shadow.light, i)}
}

@media (prefers-color-scheme: dark) {
  :root:not([data-theme='light']) {
${ii}color-scheme: dark;
${colorVars(themes.dark, ii)}
${shadowVars(shadow.dark, ii)}
  }
}

:root[data-theme='dark'] {
${i}color-scheme: dark;
${colorVars(themes.dark, i)}
${shadowVars(shadow.dark, i)}
}

@media (prefers-reduced-motion: reduce) {
  :root {
${Object.keys(motion.duration).map((k) => `${ii}--duration-${k}: 0ms;`).join('\n')}
  }
}
`;
}
