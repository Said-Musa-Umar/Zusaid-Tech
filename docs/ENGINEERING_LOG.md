# Engineering log

Newest first. One entry per stage or significant change.

## 2026-11-29: Stage 0 and Stage 1a

**Inspected first.** The repository held one placeholder file (`Zusaid Tech`, 1 byte, Feb 2026) and no code. The marketing site zusaid.com is built on Lovable and is not in this repository. Nothing existing was overwritten.

**Founder decisions.** Next.js + Supabase. Responsive web first. Code lives in `Said-Musa-Umar/Zusaid-Tech`. PRD Release 1 scope accepted (Nigeria first, English, existing Zusaid identity).

**Built.**
- `20261129000100_foundation.sql`: `private` schema, UUID v7 generator, `updated_at` trigger, audit log and `private.audit()`.
- `20261129000200_identity_profiles.sql`: `profiles`, `personal_profiles`, `business_profiles`, `business_memberships`, `categories`, reserved handles, handle and time-zone validation triggers, authorisation helpers, column-level grants, RLS policies, and RPCs `is_handle_available`, `create_personal_profile`, `create_business_profile` and `my_profiles`.
- Test runner `scripts/db-test.sh` with a Supabase stand-in that reproduces Supabase's default grants, plus four SQL test files.
- ADRs 0001–0005, roadmap, open issues, tech debt.

**Verified.** 90 assertions pass on PostgreSQL 16.13 (throwaway cluster). They cover handle rules, onboarding RPCs, public vs owner visibility of suspended profiles, cross-user and cross-business isolation, column protection (no self-verification, no handle or kind changes), role differences (owner, admin, editor, removed), kind pinning, one-owner rule, audit entries, and account-deletion behaviour.

**Not yet verified.** Running the migrations on a real Supabase project (`supabase db push`). This needs a project and access, which come in Stage 1b.

**Environment limits this session.** Package installs were blocked, so no Next.js code was written: it could not have been built or tested. GitHub push access was not granted, so the work was delivered as a commit plus patch.
