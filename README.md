# Zusaid

Zusaid is an AI-powered global business and professional network. People and businesses get a profile, publish content, find each other, and use an AI studio that produces approved marketing content for their business.

The product requirements live in the Zusaid PRD (15 Nov 2026). This repository holds the production code.

## Status

| Stage | Scope | State |
|---|---|---|
| 0 | Repository foundation, architecture decision records, engineering log | Done |
| 1a | Identity and profiles database: personal and business profiles, memberships, row-level security, onboarding RPCs | Done, 90 DB assertions passing |
| 1b | Web app shell: Next.js, design system, Supabase Auth (email, phone, Google) | Foundations done (CI, design tokens, domain package). App blocked on package installs |
| 1c | Onboarding, profile pages, profile switcher | Planned |

The full plan is in [docs/ROADMAP.md](docs/ROADMAP.md). What changed and why is in [docs/ENGINEERING_LOG.md](docs/ENGINEERING_LOG.md).

## Stack

- **Web:** Next.js (App Router, TypeScript, server rendering for public profiles). Arrives in Stage 1b.
- **Backend:** Supabase. Postgres with row-level security, Auth, Storage and Realtime. Domain logic sits in a TypeScript modular monolith.
- **Mobile:** React Native, later, sharing types and the same backend.

The reasoning is in [docs/adr/](docs/adr).

## Repository layout

```
packages/
  domain/          Shared rules (handles, error keys) mirrored from the DB, with drift tests
  design-tokens/   Colour, type, space, motion tokens → tokens.css
supabase/
  migrations/      Ordered SQL migrations (the source of truth for the schema)
  tests/           SQL test suite (identity switching + assertions)
scripts/
  db-test.sh       Runs migrations + tests on a throwaway Postgres or $DATABASE_URL
  local-db/        Supabase stand-ins used only by the test runner
docs/
  adr/             Architecture decision records
  ROADMAP.md       Stages and their exit criteria
  ENGINEERING_LOG.md, OPEN_ISSUES.md, TECH_DEBT.md
```

## Running the tests

```bash
npm run test:packages   # unit tests (Node 22.18+, no install needed)
npm run typecheck       # needs TypeScript 7 (tsc) on PATH
npm run test:db         # migrations + SQL tests
```

CI runs all three on every pull request.

## Running the database tests

Requirements: PostgreSQL 15 or later server binaries (`initdb`, `pg_ctl`, `psql`).

```bash
scripts/db-test.sh
# or against a disposable database:
DATABASE_URL=postgresql://user@host/empty_db scripts/db-test.sh
```

The script creates a temporary cluster and loads a minimal Supabase Auth stand-in. It then applies every migration and runs `supabase/tests/*.sql`, stopping at the first failed assertion.

## Applying to a Supabase project

```bash
supabase link --project-ref <ref>
supabase db push
```

Never run `scripts/local-db/supabase_shim.sql` against a Supabase project. It only exists for plain-Postgres testing.
