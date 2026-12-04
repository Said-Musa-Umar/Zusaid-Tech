# Environments

Only public identifiers are recorded here. Database passwords, the service-role key and any secret key must never be committed, pasted in chat, or placed in client code.

## Staging: `zusaid-staging`

| Item | Value |
|---|---|
| Supabase organisation | Zusaid |
| Project ref | `gsgsfohrdwoedudkldvv` |
| API URL | `https://gsgsfohrdwoedudkldvv.supabase.co` |
| Publishable key (safe for browsers) | `sb_publishable_CrOUfjNq_P0u-T_9tSA8Iw_1ae_IBJK` |
| Region | eu-west-1 (Ireland) |
| Postgres | 17 |
| Created | 2026-12-03 |

Migrations applied on 2026-12-03, in order: `foundation`, `identity_profiles`, `rpc_input_errors`, `launch_categories`. They are the same SQL as `supabase/migrations/`. Applying them through the connector gives them new version stamps, so the repo's filenames and the project's migration history differ in name only. When the Supabase CLI is linked in Stage 1b, history will be reconciled with `supabase migration repair`.

State after applying: 5 tables in `public`, row-level security on all five, 21 categories (4 sectors, 17 sub-categories), no users or profiles.

Security advisor (2026-12-04): 4 warnings, all intentional. They flag the four onboarding and switcher RPCs (`create_personal_profile`, `create_business_profile`, `is_handle_available`, `my_profiles`) as callable by signed-in users. That is their purpose. Each is `SECURITY DEFINER` with an empty `search_path`, checks `auth.uid()` itself, and is not executable by `anon`.

### Not yet configured (dashboard settings)
- Auth: Site URL and redirect URLs (set when the web app has a staging address).
- Auth: Google provider (needs a Google Cloud OAuth client).
- Auth: email confirmation on, minimum password length 12 if passwords are used, leaked-password protection (Pro plan feature).
- Custom SMTP for auth emails (the built-in sender is heavily rate-limited).
- Backups and point-in-time recovery (plan dependent).

## Unused: `zusaid.co@gmail.com's Project`
Created 2026-08-02 in eu-west-1, never initialised (status `COMING_UP`, database unreachable). Not used. Delete only with the founder's explicit approval.

## Production
Not created yet. Create `zusaid-production` before the pilot.
