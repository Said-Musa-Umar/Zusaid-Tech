# Open issues

Questions that block or shape upcoming work. Close each one with a dated decision.

| # | Issue | Needed by | Owner |
|---|---|---|---|
| 1 | **Staging auth settings.** Set Site URL and redirects, enable Google (needs a Google Cloud OAuth client), email confirmation, custom SMTP. See docs/ENVIRONMENTS.md. | Stage 1b | Founder + engineering |
| 3 | **Hosting region.** Supabase has no African region. Measure latency from Kano and Lagos to the EU and other candidate regions, then choose. Also covers the data-protection review under Nigerian law (NDPA 2023), PRD Q6. | Stage 1b | Engineering + legal |
| 4 | **Account deletion flow.** Deleting an account that belongs to a business is blocked by design (FK restrict). The flow must transfer ownership or close the business first, and handle personal data deletion under NDPA. | Before pilot | Engineering |
| 6 | **Google OAuth client.** Create a Google Cloud OAuth client for Zusaid sign-in (email + Google only at launch; SMS deferred). | Stage 1b | Founder |

## Closed

- 2026-11-29: GitHub access for Claude on `Said-Musa-Umar/Zusaid-Tech` is working (branches and pull requests).
- 2026-12-03: Launch decisions: pilot city Kano; sectors Fashion & beauty, Food & catering, Tech & digital services, Agriculture & agro-processing (seeded in migration 0004); minimum age 18+; sign-in by email and Google only, phone/SMS deferred.
- 2026-12-03: Supabase project `zusaid-staging` created and migrated (docs/ENVIRONMENTS.md).

- Mascot: founder to approve the character and the name "Zu", and to run a trademark and look-alike check before merchandise or campaigns.
- Brand colours differ: the character brief gives #0D2420 / #D6F086, the design tokens (sampled from the logo file) use #03181B / #DDF773. Founder to confirm which is canonical.
