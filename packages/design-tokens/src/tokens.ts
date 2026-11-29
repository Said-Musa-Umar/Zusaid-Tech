/**
 * Zusaid design tokens: the single source of truth for colour, type, space,
 * radius, elevation and motion. `scripts/build-css.ts` turns this into
 * `tokens.css` (CSS custom properties); apps consume the CSS, and TypeScript
 * code can import these values directly.
 *
 * Brand anchors, sampled from the official logo file:
 *   ink  #03181B: the near-black teal of the logo tile
 *   lime #DDF773: the logo mark
 *
 * Design intent: calm, precise and premium. Ink and paper do most of the work;
 * lime is reserved for the single most important action or highlight on a
 * screen, so it keeps its meaning. Lime is only ever a fill behind ink text, or
 * text on ink: it fails contrast as text on light backgrounds.
 */

export const palette = {
  ink: {
    50: '#F3F6F4',
    100: '#E3EBEA',
    200: '#C5D4D4',
    300: '#9AB2B3',
    400: '#6F8F91',
    500: '#4A6F72',
    600: '#2C5559',
    700: '#1A4044',
    800: '#0E2F33',
    900: '#072226',
    950: '#03181B',
  },
  lime: {
    100: '#F4FCD2',
    200: '#EAFAA6',
    300: '#E3F98C',
    400: '#DDF773',
    500: '#C8E655',
    600: '#A6C437',
    700: '#7E9725',
    800: '#5A6C1B',
    900: '#4F5F15',
  },
  paper: '#F7F6F1',
  white: '#FFFFFF',
  red: { light: '#C42B1C', dark: '#FF8A7A' },
  green: { light: '#1B7F4E', dark: '#5FD49A' },
  amber: { light: '#9A5B00', dark: '#F2B54A' },
} as const;

/** Semantic colour roles. Components use these, never the raw palette. */
export interface ColorTheme {
  /** Page background. */
  bg: string;
  /** Cards, sheets, inputs. */
  surface: string;
  /** Popovers, menus, raised cards. */
  surfaceRaised: string;
  /** Hover/pressed tint for neutral controls. */
  surfaceHover: string;
  /** Primary text. */
  text: string;
  /** Secondary text: metadata, helper text. */
  textMuted: string;
  /** Text on accent fills. */
  textOnAccent: string;
  /** Decorative dividers (no contrast requirement). */
  borderSubtle: string;
  /** Input and control outlines (≥ 3:1 against surface, WCAG 1.4.11). */
  borderStrong: string;
  /** Primary action fill. */
  accent: string;
  accentHover: string;
  /** Links and inline accent text (≥ 4.5:1). */
  accentText: string;
  /** Keyboard focus ring (≥ 3:1 against bg and surface). */
  focus: string;
  danger: string;
  success: string;
  warning: string;
}

export const themes: { light: ColorTheme; dark: ColorTheme } = {
  light: {
    bg: palette.paper,
    surface: palette.white,
    surfaceRaised: palette.white,
    surfaceHover: palette.ink[50],
    text: palette.ink[950],
    textMuted: palette.ink[500],
    textOnAccent: palette.ink[950],
    borderSubtle: palette.ink[100],
    borderStrong: palette.ink[400],
    accent: palette.lime[400],
    accentHover: palette.lime[500],
    accentText: palette.lime[900],
    focus: palette.ink[950],
    danger: palette.red.light,
    success: palette.green.light,
    warning: palette.amber.light,
  },
  dark: {
    bg: palette.ink[950],
    surface: palette.ink[900],
    surfaceRaised: palette.ink[800],
    surfaceHover: palette.ink[800],
    text: palette.ink[50],
    textMuted: palette.ink[300],
    textOnAccent: palette.ink[950],
    borderSubtle: palette.ink[800],
    borderStrong: palette.ink[500],
    accent: palette.lime[400],
    accentHover: palette.lime[300],
    accentText: palette.lime[400],
    focus: palette.lime[400],
    danger: palette.red.dark,
    success: palette.green.dark,
    warning: palette.amber.dark,
  },
};

/**
 * Type. The brand typeface is chosen in Stage 1b and loaded via next/font
 * (self-hosted, no layout shift); it is injected as --font-brand. Until then
 * the system stack renders. Sizes are rem on a 16px root, so they respect the
 * user's browser font-size setting.
 */
export const typography = {
  family: {
    sans: 'var(--font-brand, ui-sans-serif), system-ui, -apple-system, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif',
    mono: 'ui-monospace, SFMono-Regular, Menlo, Consolas, "Liberation Mono", monospace',
  },
  /** [font-size, line-height] */
  size: {
    xs: ['0.75rem', '1rem'],
    sm: ['0.875rem', '1.25rem'],
    md: ['1rem', '1.5rem'],
    lg: ['1.125rem', '1.75rem'],
    xl: ['1.25rem', '1.75rem'],
    '2xl': ['1.5rem', '2rem'],
    '3xl': ['1.875rem', '2.25rem'],
    '4xl': ['2.25rem', '2.5rem'],
    '5xl': ['3rem', '1.1'],
    '6xl': ['3.75rem', '1.05'],
  },
  weight: { regular: '400', medium: '500', semibold: '600', bold: '700' },
  tracking: { tight: '-0.02em', normal: '0', wide: '0.02em' },
} as const;

/** 4px grid. */
export const space = {
  0: '0',
  1: '0.25rem',
  2: '0.5rem',
  3: '0.75rem',
  4: '1rem',
  5: '1.25rem',
  6: '1.5rem',
  8: '2rem',
  10: '2.5rem',
  12: '3rem',
  16: '4rem',
  20: '5rem',
  24: '6rem',
} as const;

/** Generous rounding, echoing the looping curves of the logo mark. */
export const radius = {
  sm: '6px',
  md: '10px',
  lg: '16px',
  xl: '24px',
  full: '9999px',
} as const;

export const shadow = {
  light: {
    sm: '0 1px 2px rgb(3 24 27 / 0.06)',
    md: '0 4px 12px rgb(3 24 27 / 0.08), 0 1px 2px rgb(3 24 27 / 0.04)',
    lg: '0 16px 40px rgb(3 24 27 / 0.12), 0 2px 6px rgb(3 24 27 / 0.06)',
  },
  dark: {
    sm: '0 1px 2px rgb(0 0 0 / 0.4)',
    md: '0 4px 12px rgb(0 0 0 / 0.45)',
    lg: '0 16px 40px rgb(0 0 0 / 0.55)',
  },
} as const;

/**
 * Motion: short and purposeful. Only opacity and transform are animated
 * (compositor-only, no layout). Durations collapse to 0 under
 * prefers-reduced-motion (handled in tokens.css).
 */
export const motion = {
  duration: { instant: '80ms', fast: '140ms', base: '220ms', slow: '320ms' },
  easing: {
    standard: 'cubic-bezier(0.2, 0, 0, 1)',
    enter: 'cubic-bezier(0, 0, 0, 1)',
    exit: 'cubic-bezier(0.3, 0, 1, 1)',
  },
} as const;

/** Layout breakpoints (min-width): phone < sm ≤ tablet < lg ≤ desktop. */
export const breakpoints = { sm: '640px', md: '768px', lg: '1024px', xl: '1280px', '2xl': '1536px' } as const;

export const zIndex = { base: 0, sticky: 100, header: 200, overlay: 300, modal: 400, toast: 500 } as const;
