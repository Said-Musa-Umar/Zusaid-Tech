# ADR 0001: Next.js + Supabase, organised as a modular monolith

- Status: Accepted (founder decision, 29 Nov 2026)
- Context source: PRD §13, Technical architecture

## Context

Zusaid needs accounts, profiles, a social graph, media, messaging, an AI studio and scheduling. The team is small. The PRD recommends managed services and one deployable with clear module boundaries, split into services only when traffic or team size demands it.

## Decision

- **Supabase** provides managed Postgres (with row-level security), Auth (email, phone OTP, Google), Storage, Realtime, and Edge Functions for webhooks.
- **Next.js (App Router, TypeScript)** is the web client and the server-side application layer: server components, route handlers and server actions.
- Domain logic is organised as modules: `accounts`, `profiles`, `social`, `content`, `messaging`, `ai`, `search`, `billing`. Each module owns its tables, RPCs and TypeScript service code, so any module can be split out later.
- Slow work (video, AI generation, publishing, notifications) runs in background workers through a job queue. The queue technology is decided in the stage that first needs it.

## Consequences

- One Postgres is the source of truth. Row-level security is the second line of defence behind application checks (ADR 0004).
- Supabase is open source and standard Postgres, so lock-in is limited to Auth, Storage and Realtime APIs, all of which have migration paths.
- Supabase has no African region at the time of writing. We will pick the closest region with good latency to Nigeria and measure it in Stage 1b (OPEN_ISSUES #3). Media goes through a CDN.
