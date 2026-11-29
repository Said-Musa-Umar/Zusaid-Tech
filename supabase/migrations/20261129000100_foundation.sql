-- =============================================================================
-- Zusaid · Migration 0001 · Foundation
--
-- Shared building blocks used by every later migration:
--   * `private` schema: helpers, audit log and reference data that must never
--     be reachable through the Supabase Data API (only `public` is exposed).
--   * UUID v7 generator (time-ordered, index-friendly, safe to expose).
--   * `updated_at` trigger function.
--   * Audit log.
--
-- See docs/adr/0004-database-security-model.md and 0005-identifiers-and-handles.md
-- =============================================================================

create schema if not exists private;
revoke all on schema private from public;
-- API roles need USAGE so RLS policies and column defaults can call helper
-- functions. The schema is not exposed by the Data API, so nothing in it can
-- be called directly over HTTP.
grant usage on schema private to anon, authenticated, service_role;

-- -----------------------------------------------------------------------------
-- UUID v7 (RFC 9562): 48-bit unix-ms timestamp + random bits.
-- Built on gen_random_uuid() (core since PG13), so no extension is required.
-- Bits 52 and 53 turn the v4 version nibble (0100) into v7 (0111); the
-- RFC variant bits set by gen_random_uuid() are already correct.
-- -----------------------------------------------------------------------------
create or replace function private.uuid_generate_v7()
returns uuid
language plpgsql
volatile
parallel safe
set search_path = ''
as $$
declare
  v_bytes bytea;
begin
  v_bytes := overlay(
    uuid_send(gen_random_uuid())
    placing substring(int8send(floor(extract(epoch from clock_timestamp()) * 1000)::bigint) from 3)
    from 1 for 6
  );
  v_bytes := set_bit(set_bit(v_bytes, 53, 1), 52, 1);
  return encode(v_bytes, 'hex')::uuid;
end;
$$;

revoke all on function private.uuid_generate_v7() from public;
grant execute on function private.uuid_generate_v7() to anon, authenticated, service_role;

-- -----------------------------------------------------------------------------
-- updated_at maintenance
-- -----------------------------------------------------------------------------
create or replace function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function private.set_updated_at() from public;

-- -----------------------------------------------------------------------------
-- Audit log: append-only record of security-relevant actions.
-- Lives in `private`: readable only by service_role / trust staff tooling.
-- Written exclusively by SECURITY DEFINER functions via private.audit().
-- -----------------------------------------------------------------------------
create table private.audit_log (
  id            uuid primary key default private.uuid_generate_v7(),
  actor_user_id uuid,                -- auth.users.id; no FK so the trail survives account deletion
  profile_id    uuid,                -- acting/affected profile; no FK for the same reason
  action        text not null check (action ~ '^[a-z][a-z0-9_.]{2,63}$'),
  target_type   text check (target_type ~ '^[a-z][a-z0-9_]{1,63}$'),
  target_id     uuid,
  metadata      jsonb not null default '{}'::jsonb check (jsonb_typeof(metadata) = 'object'),
  created_at    timestamptz not null default now()
);

create index audit_log_profile_created_idx on private.audit_log (profile_id, created_at desc);
create index audit_log_actor_created_idx   on private.audit_log (actor_user_id, created_at desc);

revoke all on table private.audit_log from public, anon, authenticated;
grant select on table private.audit_log to service_role;

create or replace function private.audit(
  p_action      text,
  p_profile_id  uuid,
  p_target_type text default null,
  p_target_id   uuid default null,
  p_metadata    jsonb default '{}'::jsonb
)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.audit_log (actor_user_id, profile_id, action, target_type, target_id, metadata)
  values ((select auth.uid()), p_profile_id, p_action, p_target_type, p_target_id, coalesce(p_metadata, '{}'::jsonb));
$$;

revoke all on function private.audit(text, uuid, text, uuid, jsonb) from public, anon, authenticated;
