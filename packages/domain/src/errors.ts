/**
 * Stable error keys raised by Zusaid's database RPCs, and the copy users see.
 * The key set must equal what the migrations raise; a test enforces this.
 */

export const RPC_ERROR_KEYS = [
  'not_authenticated',
  'handle_invalid',
  'handle_reserved',
  'handle_taken',
  'personal_profile_exists',
  'personal_profile_required',
  'business_limit_reached',
  'invalid_category',
  'invalid_time_zone',
  'display_name_invalid',
  'country_code_invalid',
  'city_invalid',
  'bio_invalid',
  'headline_invalid',
  'description_invalid',
  'currency_invalid',
  'input_invalid',
] as const;

export type RpcErrorKey = (typeof RPC_ERROR_KEYS)[number];

export type FormField =
  | 'handle'
  | 'display_name'
  | 'country_code'
  | 'city'
  | 'bio'
  | 'headline'
  | 'description'
  | 'category'
  | 'time_zone'
  | 'currency';

export interface UserFacingError {
  /** Stable key, or 'unknown' / 'network' when the error is not one of ours. */
  key: RpcErrorKey | 'unknown' | 'network';
  /** Plain-language message suitable for display. */
  message: string;
  /** The form field to attach the message to, when there is one. */
  field?: FormField;
  /** Whether trying the same action again might succeed. */
  retryable: boolean;
}

type Entry = Omit<UserFacingError, 'key'>;

const ENTRIES: Record<RpcErrorKey, Entry> = {
  not_authenticated: { message: 'Your session has ended. Please sign in again.', retryable: false },
  handle_invalid: {
    field: 'handle',
    message: 'Use 3–30 letters, numbers or single underscores. It can’t start or end with an underscore or be only numbers.',
    retryable: false,
  },
  handle_reserved: { field: 'handle', message: 'That username is reserved. Please choose another.', retryable: false },
  handle_taken: { field: 'handle', message: 'That username is already taken.', retryable: false },
  personal_profile_exists: { message: 'You’ve already set up your personal profile.', retryable: false },
  personal_profile_required: {
    message: 'Set up your personal profile first. Every business on Zusaid is run by real people.',
    retryable: false,
  },
  business_limit_reached: {
    message: 'You’ve reached the maximum number of businesses for one account.',
    retryable: false,
  },
  invalid_category: { field: 'category', message: 'Please choose a category from the list.', retryable: false },
  invalid_time_zone: { field: 'time_zone', message: 'Please choose a valid time zone.', retryable: false },
  display_name_invalid: { field: 'display_name', message: 'Enter a name between 1 and 80 characters.', retryable: false },
  country_code_invalid: { field: 'country_code', message: 'Please choose a country from the list.', retryable: false },
  city_invalid: { field: 'city', message: 'Enter a city name of up to 80 characters.', retryable: false },
  bio_invalid: { field: 'bio', message: 'Keep your bio to 300 characters or fewer.', retryable: false },
  headline_invalid: { field: 'headline', message: 'Keep your headline to 120 characters or fewer.', retryable: false },
  description_invalid: {
    field: 'description',
    message: 'Keep the description to 2,000 characters or fewer.',
    retryable: false,
  },
  currency_invalid: { field: 'currency', message: 'Please choose a currency from the list.', retryable: false },
  input_invalid: { message: 'Some details weren’t accepted. Please check the form and try again.', retryable: false },
};

const KEY_SET: ReadonlySet<string> = new Set(RPC_ERROR_KEYS);

export function isRpcErrorKey(value: unknown): value is RpcErrorKey {
  return typeof value === 'string' && KEY_SET.has(value);
}

export function describeRpcError(key: RpcErrorKey): UserFacingError {
  return { key, ...ENTRIES[key] };
}

/**
 * Turn anything thrown by a Supabase call into something safe to show.
 * Only the error's `message` is inspected, and only as an exact key match;
 * free-text database messages are never parsed or shown to users.
 */
export function toUserFacingError(error: unknown): UserFacingError {
  if (error && typeof error === 'object') {
    const message = (error as { message?: unknown }).message;
    if (isRpcErrorKey(message)) {
      return describeRpcError(message);
    }
    // fetch() rejects with a TypeError when the network is unreachable.
    if (error instanceof TypeError) {
      return {
        key: 'network',
        message: 'We couldn’t reach Zusaid. Check your connection and try again.',
        retryable: true,
      };
    }
  }
  return { key: 'unknown', message: 'Something went wrong on our side. Please try again.', retryable: true };
}
