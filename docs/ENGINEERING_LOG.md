# Engineering log

Newest first. One entry per stage or significant change.

## 2026-12-08: Brand character package (`packages/mascot`)

Founder asked for an original brand character usable in the product. Added Zu: ten poses as transparent WebP (256, 512, 960), a framework-free pose catalogue, a React component and stylesheet, and the Blender source that renders them. See `packages/mascot/README.md`.

**Verified.** Package tests pass (all assets present and within weight budget). The component typechecked and rendered all ten poses at 390px and 1280px in Chromium from a scratch React 19 app, with no horizontal overflow.

**Not done.** No screen uses it yet, because the Next.js app (Stage 1b) does not exist. zusaid.com was not changed.

## 2026-12-04: Staging environment

The only existing Supabase project was an uninitialised default (unreachable since August), so it was left alone. With founder approval, `zusaid-staging` was created (eu-west-1, Postgres 17) and the four migrations applied. Verified: 5 tables with RLS, 21 categories, security advisor shows only the four intentional RPC warnings. Details in docs/ENVIRONMENTS.md.

## 2026-12-03: Launch decisions applied

PRs #1 and #2 merged to main (CI green). Founder decisions: Kano pilot, four launch sectors, 18+, email + Google sign-in only. Migration 0004 seeds the sector taxonomy (4 sectors, 17 sub-categories) with tests. Still blocked: package installs (Next.js app) and a Supabase project (no Supabase connector is connected to this chat).

## 2026-11-29: Stage 1b foundations (no-install parts)

Package installs were still blocked, so the Next.js app itself was not started. Everything below runs on Node 22 and Postgres alone, with no dependencies.

**Built.**
- **Migration 0003, `rpc_input_errors`.** Onboarding RPCs now turn every check-constraint failure into a stable key (`display_name_invalid`, `country_code_invalid`, `city_invalid`, `bio_invalid`, `headline_invalid`, `description_invalid`, `currency_invalid`, fallback `input_invalid`). The mapping uses the structured `CONSTRAINT_NAME` and `COLUMN_NAME` diagnostics, never message text. Behaviour is otherwise unchanged.
- **`packages/domain`.** Handle rules mirrored from the database for instant form feedback, plus error key → user copy (`toUserFacingError`), which never passes raw database text through.
- **`packages/design-tokens`.** Colour (light and dark), type scale, 4px spacing, radii, shadows, motion (with reduced-motion support), breakpoints and z-index, generated into `tokens.css`. Brand anchors were sampled from the official logo file: ink `#03181B`, lime `#DDF773`.
- **CI (`.github/workflows/ci.yml`).** Typecheck, unit tests, and migrations plus SQL tests on a throwaway Postgres 16, on every pull request and on pushes to main.

**Drift guards.** These tests fail if the TypeScript and SQL rules ever disagree:
- One handle fixture (25 cases) runs through both the TypeScript rules and `private.handle_problem`.
- The reserved-handle list in TypeScript is compared with the migration seed.
- The set of error keys in TypeScript is compared with every key the migrations can raise. This guard caught a parser bug in its own first run.

**Verified.** 129 database assertions and 19 package tests pass. `tsc` (strict, `exactOptionalPropertyTypes`, `noUncheckedIndexedAccess`) reports no errors. Contrast: body text ≥ 7:1, secondary text and links ≥ 4.5:1, control outlines and focus rings ≥ 3:1, in both themes.

## 2026-11-29: Stage 0 and Stage 1a

**Inspected first.** The repository held one placeholder file (`Zusaid Tech`, 1 byte, Feb 2026) and no code. The marketing site zusaid.com is built on Lovable and is not in this repository. Nothing existing was overwritten.

**Founder decisions.** Next.js + Supabase. Responsive web first. Code lives in `Said-Musa-Umar/Zusaid-Tech`. PRD Release 1 scope accepted (Nigeria first, English, existing Zusaid identity).

**Built.**
- `20261129000100_foundation.sql`: `private` schema, UUID v7 generator, `updated_at` trigger, audit log and `private.audit()`.
- `20261129000200_identity_profiles.sql`: `profiles`, `personal_profiles`, `business_profiles`, `business_memberships`, `categories`, reserved handles, handle and time-zone validation triggers, authorisation helpers, column-level grants, RLS policies, and RPCs `is_handle_available`, `create_personal_profile`, `create_business_profile` and `my_profiles`.
- Test runner `scripts/db-test.sh` with a Supabase stand-in that reproduces Supabase's default grants, plus four SQL test files.
- ADRs 0001–0005, roadmap, open issues, tech debt.

**Verified.** 90 assertions pass on PostgreSQL 16.15 (throwaway cluster). They cover handle rules, onboarding RPCs, public vs owner visibility of suspended profiles, cross-user and cross-business isolation, column protection (no self-verification, no handle or kind changes), role differences (owner, admin, editor, removed), kind pinning, one-owner rule, audit entries, and account-deletion behaviour.

**Not yet verified.** Running the migrations on a real Supabase project (`supabase db push`). This needs a project and access, which come in Stage 1b.

**Environment limits this session.** Package installs were blocked, so no Next.js code was written: it could not have been built or tested. Delivered as branch `stage-1a/identity-profiles-schema` with a pull request.
