# ADR 0004: Database security model

- Status: Accepted

## Context

Supabase exposes the `public` schema over HTTP to every client holding the anon key. By default, new tables and functions are granted to the API roles (`anon`, `authenticated`). A single missing check could leak one business's data to another.

## Decision

1. **Row-level security on every `public` table.** It is the second line of defence. The application still checks permissions, but a missed check cannot leak data.
2. **Least privilege.** Each migration revokes Supabase's default grants and grants only what is needed. UPDATE is granted column by column, so `handle`, `kind`, `status`, `verification_level` and ownership columns cannot be changed by users at all. They change only through audited flows.
3. **Multi-row writes go through RPCs.** Creating a profile plus its detail row plus an owner membership is one `SECURITY DEFINER` function. Such functions always set `search_path = ''` and fully qualify every name. The API roles have no INSERT or DELETE on these tables.
4. **The `private` schema** holds helpers, the audit log and reference data. It is not exposed by the Data API. Policy helpers are `SECURITY DEFINER` so policies do not recurse into each other.
5. **Caller identity** is read as `(select auth.uid())` so Postgres evaluates it once per statement, not once per row.
6. **Stable error keys.** RPCs raise machine-readable messages (`handle_taken`, `business_limit_reached`) that the client maps to copy.
7. **Audit log.** Security-relevant actions write to `private.audit_log` with the acting user. It has no foreign keys, so the trail survives account deletion.

## Consequences

- Every new table needs explicit grants, policies and tests. The test suite runs under the real `anon` and `authenticated` roles with Supabase's default grants reproduced, so a forgotten revoke fails the tests.
- RPCs are the public contract for complex writes. Their signatures are versioned like an API.
