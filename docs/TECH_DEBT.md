# Technical debt

Known, deliberate shortcuts. Each has a trigger for when it must be paid.

| # | Item | Why it is acceptable now | Pay it when |
|---|---|---|---|
| 1 | `business_profiles.hours` is validated only as a JSON object, not a full schema. | No UI writes it yet. | Stage 1c, when the hours editor ships: add a JSON schema check or a typed table. |
| 2 | Handles cannot be changed. | Simpler and safer for Release 1. | Before pilot: an audited, rate-limited change flow with redirects from old handles. |
| 3 | No rate limiting on `is_handle_available` beyond requiring sign-in. | Requires an authenticated session, so enumeration is bounded per account. | Stage 1b: API-level rate limits (edge middleware or Supabase rate limiting). |
| 4 | Business owner limit (10) is a constant inside `create_business_profile`. | One well-tested number. | When plans differ by tier (Stage 9): move to `plans.limits`. |
| 5 | `profiles` SELECT policy evaluates `can_manage_profile()` for rows that are not public. | Cheap indexed lookups at pilot scale. | Stage 3 feed load tests: confirm query plans, restructure if p95 regresses. |
| 6 | Supabase CLI `config.toml` is not committed yet. | `supabase init` generates it for the project's CLI version. | Stage 1b, together with the first `supabase db push`. |
| 7 | The SQL test suite uses a homemade harness instead of pgTAP. | pgTAP was not installable in the build environment. The harness is about 80 lines and runs anywhere. | Optional: migrate to pgTAP (`supabase test db`) once CI has it. |
