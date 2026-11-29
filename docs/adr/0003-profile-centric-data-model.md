# ADR 0003: Every actor is a profile

- Status: Accepted
- Context source: PRD §3 and §14

## Context

One person can act as themselves or as any business they work for. Posts, follows, comments, messages and reviews must work the same way for both.

## Decision

- `public.profiles` is the single actor table, with `kind` set to `personal` or `business`.
- `personal_profiles` (exactly one per `auth.users` row) and `business_profiles` hold the fields specific to each kind. A composite foreign key `(profile_id, profile_kind) → profiles(id, kind)` makes it impossible to attach the wrong detail row to a profile.
- People act for businesses through `business_memberships` (role: owner, admin, editor, analyst or support; status: invited, active or removed). Release 1 enforces exactly one active owner per business with a partial unique index.
- A business can only be created by a user who already has a personal profile, so a business is always run by identifiable people.
- Later tables (posts, follows, messages and so on) reference `profiles.id`. Where a business acts, they also record the acting `user_id` for accountability.

## Consequences

- The profile switcher is one RPC (`my_profiles()`). Feeds, search and permissions handle a single kind of actor.
- Each business-scoped query must check membership. This is centralised in `private.has_business_role()` and enforced by row-level security (ADR 0004).
