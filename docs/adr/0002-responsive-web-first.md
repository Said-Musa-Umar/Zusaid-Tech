# ADR 0002: Responsive web first, React Native second

- Status: Accepted (founder decision, 29 Nov 2026)

## Context

The PRD targets iOS, Android and web. Public business profiles must be discoverable by search engines and shareable as links. The team is small.

## Decision

Build a responsive Next.js web app for mobile, tablet and desktop first. Public profile pages are server-rendered with proper metadata. The React Native app follows on the same Supabase backend, with types shared from a common package.

## Consequences

- One client to build and test during the pilot. Links work everywhere from day one.
- Full-screen vertical video (reels) on mobile web needs careful performance work. Native playback quality arrives with the React Native app.
- The repository will become a monorepo (`apps/web`, later `apps/mobile`, `packages/*`) when the second client starts. Stage 1b sets up the structure so that move is cheap.
