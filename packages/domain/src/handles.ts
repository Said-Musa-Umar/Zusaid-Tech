/**
 * Handle rules, mirrored from the database (supabase/migrations/…_identity_profiles.sql,
 * `private.handle_problem`). The database is the authority: these functions exist
 * so forms can give instant feedback without a round trip. Tests run the same
 * fixture through both implementations to keep them identical.
 */

export const HANDLE_MIN_LENGTH = 3;
export const HANDLE_MAX_LENGTH = 30;

/** Route, staff and system words nobody may claim. Must equal private.reserved_handles. */
export const RESERVED_HANDLES: ReadonlySet<string> = new Set([
  'about', 'account', 'accounts', 'admin', 'administrator', 'api', 'app',
  'assets', 'auth', 'billing', 'blog', 'business', 'businesses', 'careers',
  'cdn', 'contact', 'dashboard', 'developer', 'developers', 'discover',
  'docs', 'email', 'explore', 'feed', 'help', 'home', 'inbox', 'jobs',
  'legal', 'login', 'logout', 'mail', 'me', 'messages', 'mod',
  'moderator', 'new', 'notifications', 'null', 'official', 'onboarding',
  'press', 'privacy', 'profile', 'reels', 'root', 'safety', 'search',
  'security', 'settings', 'signin', 'signup', 'staff', 'static', 'status',
  'studio', 'support', 'system', 'team', 'terms', 'trust', 'undefined',
  'verified', 'verify', 'www',
]);

/** Substring that is reserved anywhere in a handle (brand impersonation). */
export const RESERVED_SUBSTRING = 'zusaid';

const HANDLE_PATTERN = /^[a-z0-9][a-z0-9_]{1,28}[a-z0-9]$/;

export type HandleProblem = 'invalid' | 'reserved';
export type HandleAvailability = 'available' | 'taken' | HandleProblem;

/**
 * Normalise exactly as the database does: `lower(btrim(x))`.
 * Note `btrim` strips only spaces, not tabs or newlines, so neither do we:
 * a handle pasted with a tab must fail here just as it fails on the server.
 */
export function normalizeHandle(input: string): string {
  return input.replace(/^ +| +$/g, '').toLowerCase();
}

/** `null` when acceptable; otherwise why not. Expects a normalised handle. */
export function handleProblem(handle: string | null | undefined): HandleProblem | null {
  if (
    handle == null ||
    !HANDLE_PATTERN.test(handle) ||
    handle.includes('__') ||
    /^[0-9]+$/.test(handle)
  ) {
    return 'invalid';
  }
  if (handle.includes(RESERVED_SUBSTRING) || RESERVED_HANDLES.has(handle)) {
    return 'reserved';
  }
  return null;
}

/**
 * Client-side pre-check. Returns a problem when the server would certainly
 * reject the handle, or `null` when only the server can decide (taken or not).
 */
export function precheckHandle(input: string): HandleProblem | null {
  return handleProblem(normalizeHandle(input));
}
