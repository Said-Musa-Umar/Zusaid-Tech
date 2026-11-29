# Roadmap: Release 1 (MVP)

Derived from PRD §16. Each stage ends with exit criteria: tests pass, every journey in scope works end to end, and the engineering log is updated. Trust and safety (reporting, blocking, rate limits) ships inside each stage, not after it.

| Stage | Scope | Exit criteria |
|---|---|---|
| **0 Foundation** ✅ | Repo conventions, ADRs, records | Docs in place |
| **1a Identity DB** ✅ | profiles, personal/business details, memberships, categories, audit log, RLS, onboarding RPCs | 90 SQL assertions pass on Postgres 16 |
| **1b Web shell + auth** (foundations ✅: CI, design tokens, domain package, stable error keys) | Next.js app (TypeScript strict), design tokens from the Zusaid identity, Supabase Auth (email OTP, phone OTP, Google), session handling, generated DB types, CI (lint, typecheck, unit, DB tests, e2e), error tracking | Sign up, sign in and sign out work on mobile and desktop. CI is green. Lighthouse performance ≥ 90 on mid-range mobile |
| **1c Onboarding + profiles** | Personal onboarding with live handle check, create-business flow, profile switcher, public profile pages (SSR, SEO metadata), profile editing | PRD journeys A and B (account and business parts) pass in e2e tests |
| **2 Catalogue + media** | Products and services, signed uploads to Storage, image processing, moderation queue hook | Business adds a product with photos; images are served optimised through the CDN |
| **3 Posts + social graph** | Posts (text and image), follow, connections, likes, comments, saves, shares, blocks, reports, home feed (follows + recency) | PRD journey E. Feed p95 < 300 ms at pilot scale |
| **4 AI studio** | AI gateway (versioned prompts, metering, cost caps), brand kit, business AI memory, captions, flyers, 7-day plan, approval, credits ledger | PRD journey C. No content publishes without approval |
| **5 Scheduling** | scheduled_posts, locking scanner, idempotent publish jobs, calendar, retries, notifications | PRD journey D. A burst load test produces no duplicate or lost posts |
| **6 Reels** | Video upload through a managed video API, reels tab | Smooth playback on a mid-range Android phone over 3G/4G |
| **7 Search + discovery** | Filters, full-text and vector search, grounded natural-language discovery, rule-based suggestions with a fair-visibility share | PRD journey F. Discovery never returns invented listings |
| **8 Messaging + inquiries** | Conversations, requests, inquiries from profile, product and reel, realtime, push | Inquiries are attributed to the content that led to them |
| **9 Analytics + billing** | Event tracking, daily rollups, dashboard, paid tier, credit packs | PRD journey G |
| **Pilot** | Release 1 exit criteria in PRD §15 | Founder go or no-go |

**Note on order.** The PRD lists AI studio before social. Here, posts come first (Stage 3) because AI publishing and scheduling create `posts` rows and need the feed to show them. The business value order is unchanged.
