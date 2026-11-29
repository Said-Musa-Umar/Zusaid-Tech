# Open issues

Questions that block or shape upcoming work. Close each one with a dated decision.

| # | Issue | Needed by | Owner |
|---|---|---|---|
| 1 | **Supabase project.** Create the organisation and projects (staging, production) and share access or keys through a secrets manager, never in chat or the repo. | Stage 1b | Founder |
| 2 | **Launch taxonomy.** Which cities and 3–5 sectors launch first (PRD Q1)? `categories` stays empty until approved, so `category_id` is optional at business creation for now. | Stage 1c | Founder |
| 3 | **Hosting region.** Supabase has no African region. Measure latency from Kano and Lagos to the EU and other candidate regions, then choose. Also covers the data-protection review under Nigerian law (NDPA 2023), PRD Q6. | Stage 1b | Engineering + legal |
| 4 | **Account deletion flow.** Deleting an account that belongs to a business is blocked by design (FK restrict). The flow must transfer ownership or close the business first, and handle personal data deletion under NDPA. | Before pilot | Engineering |
| 5 | **Minimum age** (PRD Q7). Affects sign-up and terms. | Stage 1b | Founder |
| 6 | **Google sign-in and phone OTP provider** (PRD Q3). Phone OTP needs an SMS provider with good Nigerian delivery (Termii, Twilio or similar). Cost and deliverability decide. | Stage 1b | Founder + engineering |
| 7 | **GitHub access for Claude.** Install the Claude GitHub App on `Said-Musa-Umar/Zusaid-Tech` so changes arrive as branches and pull requests. | Now | Founder |
