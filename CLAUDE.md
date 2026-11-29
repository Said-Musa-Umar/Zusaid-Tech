# Engineering rules for this repository

These rules come from the founder's brief and apply to every change, by people or by AI agents.

## Non-negotiables

1. No fake functionality. Every button does something real, end to end.
2. No hardcoded sample data standing in for production data. Seed data is allowed only for genuine reference data (for example reserved handles or a taxonomy the founder approved) and for tests.
3. Every feature has a defined user journey (see the PRD) and a working backend.
4. Every screen handles loading, empty, success and error states.
5. Every screen works on mobile, tablet and desktop.
6. Security comes first. Row-level security is on for every table in `public`. Writes that touch several rows go through `SECURITY DEFINER` functions with `set search_path = ''`. API roles get UPDATE grants column by column.
7. Performance is part of correctness: indexed queries, no N+1, optimised media, and no animation that costs frame rate.
8. A feature is not done until it has tests and they pass.
9. Work in stages (docs/ROADMAP.md). Do not start a stage before the current one meets its exit criteria.

## Conventions

- **Database:** UUID v7 primary keys (`private.uuid_generate_v7()`), `timestamptz` in UTC, check constraints instead of enum types, soft delete via `deleted_at` where recovery or audit matters. Helpers, the audit log and reference data live in the `private` schema, which the API does not expose.
- **Errors from RPCs:** the message is a stable machine key (`handle_taken`, `personal_profile_required`). The client maps keys to user-facing text. Never parse free-text error messages.
- **Migrations:** append only. Never edit a migration that has been applied to a shared environment; add a new one.
- **Tests:** every migration that adds a table, policy or RPC adds tests in `supabase/tests/`. Run `scripts/db-test.sh`.
- **Records:** update `docs/ENGINEERING_LOG.md` for every stage. Significant decisions get an ADR in `docs/adr/`. Known shortcuts go in `docs/TECH_DEBT.md` and unresolved questions in `docs/OPEN_ISSUES.md`.
- **Brand:** the wordmark is written "Zusaid", never "ZUSAID", in UI copy.
- **Benchmarks:** Figma, Notion, Instagram, LinkedIn, TikTok and Higgsfield set the quality bar in their areas. Do not copy their branding, interfaces or proprietary features.
