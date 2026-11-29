-- =============================================================================
-- Zusaid · Migration 0002 · Identity, profiles and business memberships
--
-- Model (docs/adr/0003-profile-centric-data-model.md):
--   auth.users (Supabase Auth)  1 ── 1  personal_profiles ── profiles(kind='personal')
--   auth.users                  * ── *  business_profiles ── profiles(kind='business')
--                                       via business_memberships (role, status)
--
-- Every social action in later stages points at ONE profiles.id, whether the
-- actor is a person or a business.
--
-- Write rules (docs/adr/0004-database-security-model.md):
--   * Rows that must be created together (profile + detail + owner membership)
--     are created only through SECURITY DEFINER functions, never by direct
--     INSERT from the API roles.
--   * Direct UPDATEs are allowed only on explicitly granted columns and only
--     where an RLS policy says the caller manages that profile.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Reference data: handles nobody may claim (routes, staff, brand protection).
-- -----------------------------------------------------------------------------
create table private.reserved_handles (
  handle text primary key check (handle = lower(handle))
);

insert into private.reserved_handles (handle) values
  ('about'), ('account'), ('accounts'), ('admin'), ('administrator'), ('api'), ('app'),
  ('assets'), ('auth'), ('billing'), ('blog'), ('business'), ('businesses'), ('careers'),
  ('cdn'), ('contact'), ('dashboard'), ('developer'), ('developers'), ('discover'),
  ('docs'), ('email'), ('explore'), ('feed'), ('help'), ('home'), ('inbox'), ('jobs'),
  ('legal'), ('login'), ('logout'), ('mail'), ('me'), ('messages'), ('mod'),
  ('moderator'), ('new'), ('notifications'), ('null'), ('official'), ('onboarding'),
  ('press'), ('privacy'), ('profile'), ('reels'), ('root'), ('safety'), ('search'),
  ('security'), ('settings'), ('signin'), ('signup'), ('staff'), ('static'), ('status'),
  ('studio'), ('support'), ('system'), ('team'), ('terms'), ('trust'), ('undefined'),
  ('verified'), ('verify'), ('www');

revoke all on table private.reserved_handles from public, anon, authenticated;

-- Returns NULL when the handle is acceptable, otherwise 'invalid' or 'reserved'.
-- Expects an already-normalised (lower-case, trimmed) handle.
create or replace function private.handle_problem(p_handle text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when p_handle is null
      or p_handle !~ '^[a-z0-9][a-z0-9_]{1,28}[a-z0-9]$'   -- 3–30 chars, no edge underscores
      or p_handle ~ '__'                                   -- no consecutive underscores
      or p_handle ~ '^[0-9]+$'                             -- not purely numeric
      then 'invalid'
    when p_handle like '%zusaid%'                          -- brand impersonation
      or exists (select 1 from private.reserved_handles r where r.handle = p_handle)
      then 'reserved'
    else null
  end;
$$;

revoke all on function private.handle_problem(text) from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- Categories (business taxonomy). Populated by staff via service_role.
-- The launch taxonomy depends on the founder's sector choice (OPEN_ISSUES #2).
-- -----------------------------------------------------------------------------
create table public.categories (
  id         uuid primary key default private.uuid_generate_v7(),
  parent_id  uuid references public.categories (id) on delete restrict,
  slug       text not null unique check (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$' and char_length(slug) <= 64),
  name       text not null check (char_length(btrim(name)) between 1 and 80),
  position   integer not null default 0,
  is_active  boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint categories_not_own_parent check (parent_id is distinct from id)
);

create index categories_parent_idx on public.categories (parent_id, position) where is_active;

create trigger categories_set_updated_at
  before update on public.categories
  for each row execute function private.set_updated_at();

-- -----------------------------------------------------------------------------
-- profiles: the single actor table.
-- -----------------------------------------------------------------------------
create table public.profiles (
  id           uuid primary key default private.uuid_generate_v7(),
  kind         text not null check (kind in ('personal', 'business')),
  handle       text not null,
  display_name text not null check (display_name = btrim(display_name) and char_length(display_name) between 1 and 80),
  bio          text check (char_length(bio) <= 300),
  city         text check (city = btrim(city) and char_length(city) between 1 and 80),
  country_code text check (country_code ~ '^[A-Z]{2}$'),          -- ISO 3166-1 alpha-2
  status       text not null default 'active' check (status in ('active', 'suspended', 'deactivated')),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  -- Target for composite FKs that pin each detail table to the right kind.
  constraint profiles_id_kind_key unique (id, kind)
);

-- Handles stay unique even after soft delete, so a released handle can never be
-- re-registered to impersonate the previous owner.
create unique index profiles_handle_key on public.profiles (handle);
create index profiles_location_idx on public.profiles (country_code, city) where deleted_at is null and status = 'active';

create or replace function private.profiles_validate()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_problem text;
begin
  if tg_op = 'INSERT' or new.handle is distinct from old.handle then
    v_problem := private.handle_problem(new.handle);
    if v_problem is not null then
      raise exception using errcode = 'check_violation', message = 'handle_' || v_problem,
        detail = format('Handle "%s" is %s.', new.handle, v_problem);
    end if;
  end if;
  return new;
end;
$$;

revoke all on function private.profiles_validate() from public;

create trigger profiles_validate
  before insert or update of handle on public.profiles
  for each row execute function private.profiles_validate();

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function private.set_updated_at();

-- -----------------------------------------------------------------------------
-- personal_profiles: exactly one per auth user.
-- -----------------------------------------------------------------------------
create table public.personal_profiles (
  profile_id   uuid primary key,
  profile_kind text not null default 'personal' check (profile_kind = 'personal'),
  user_id      uuid not null unique references auth.users (id) on delete cascade,
  headline     text check (char_length(headline) <= 120),
  skills       text[] not null default '{}' check (cardinality(skills) <= 50),
  interests    text[] not null default '{}' check (cardinality(interests) <= 50),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  constraint personal_profiles_profile_fk
    foreign key (profile_id, profile_kind) references public.profiles (id, kind) on delete cascade
);

create trigger personal_profiles_set_updated_at
  before update on public.personal_profiles
  for each row execute function private.set_updated_at();

-- When an auth user is deleted, the cascade removes personal_profiles; this
-- removes the now-orphaned profiles row as well.
create or replace function private.personal_profiles_after_delete()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.profiles where id = old.profile_id;
  return old;
end;
$$;

revoke all on function private.personal_profiles_after_delete() from public;

create trigger personal_profiles_after_delete
  after delete on public.personal_profiles
  for each row execute function private.personal_profiles_after_delete();

-- -----------------------------------------------------------------------------
-- business_profiles
-- -----------------------------------------------------------------------------
create table public.business_profiles (
  profile_id         uuid primary key,
  profile_kind       text not null default 'business' check (profile_kind = 'business'),
  category_id        uuid references public.categories (id) on delete restrict,
  description        text check (char_length(description) <= 2000),
  website            text check (website ~* '^https?://[^\s]+$' and char_length(website) <= 2048),
  hours              jsonb check (hours is null or jsonb_typeof(hours) = 'object'),
  service_areas      text[] not null default '{}' check (cardinality(service_areas) <= 50),
  time_zone          text not null default 'Africa/Lagos',
  currency           text not null default 'NGN' check (currency ~ '^[A-Z]{3}$'),   -- ISO 4217
  verification_level text not null default 'none'
                     check (verification_level in ('none', 'email', 'phone', 'seller', 'business')),
  created_by_user_id uuid not null references auth.users (id) on delete restrict,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  constraint business_profiles_profile_fk
    foreign key (profile_id, profile_kind) references public.profiles (id, kind) on delete cascade
);

create index business_profiles_category_idx on public.business_profiles (category_id);
create index business_profiles_created_by_idx on public.business_profiles (created_by_user_id);

create or replace function private.business_profiles_validate()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not exists (select 1 from pg_catalog.pg_timezone_names where name = new.time_zone) then
    raise exception using errcode = 'check_violation', message = 'invalid_time_zone',
      detail = format('"%s" is not a recognised IANA time zone.', new.time_zone);
  end if;
  return new;
end;
$$;

revoke all on function private.business_profiles_validate() from public;

create trigger business_profiles_validate
  before insert or update of time_zone on public.business_profiles
  for each row execute function private.business_profiles_validate();

create trigger business_profiles_set_updated_at
  before update on public.business_profiles
  for each row execute function private.set_updated_at();

-- -----------------------------------------------------------------------------
-- business_memberships: who can act for a business, and with which role.
-- user_id is ON DELETE RESTRICT on purpose: deleting an account that belongs to
-- a business must go through the account-deletion flow (ownership transfer or
-- business closure), never silently orphan the business. See OPEN_ISSUES #4.
-- -----------------------------------------------------------------------------
create table public.business_memberships (
  id                  uuid primary key default private.uuid_generate_v7(),
  business_profile_id uuid not null references public.business_profiles (profile_id) on delete cascade,
  user_id             uuid not null references auth.users (id) on delete restrict,
  role                text not null check (role in ('owner', 'admin', 'editor', 'analyst', 'support')),
  status              text not null default 'active' check (status in ('invited', 'active', 'removed')),
  invited_by_user_id  uuid references auth.users (id) on delete set null,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  constraint business_memberships_business_user_key unique (business_profile_id, user_id)
);

-- Release 1 rule: exactly one active owner per business.
create unique index business_memberships_one_owner_idx
  on public.business_memberships (business_profile_id)
  where role = 'owner' and status = 'active';

create index business_memberships_user_active_idx
  on public.business_memberships (user_id, business_profile_id)
  where status = 'active';

create trigger business_memberships_set_updated_at
  before update on public.business_memberships
  for each row execute function private.set_updated_at();

-- -----------------------------------------------------------------------------
-- Authorisation helpers (used by RLS policies and RPCs).
-- SECURITY DEFINER so policies on one table can consult another without
-- recursive RLS evaluation. `(select auth.uid())` lets the planner evaluate
-- the caller id once per statement instead of once per row.
-- -----------------------------------------------------------------------------
create or replace function private.has_business_role(p_business_profile_id uuid, p_roles text[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.business_memberships m
    where m.business_profile_id = p_business_profile_id
      and m.user_id = (select auth.uid())
      and m.status = 'active'
      and m.role = any (p_roles)
  );
$$;

create or replace function private.owns_personal_profile(p_profile_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.personal_profiles pp
    where pp.profile_id = p_profile_id and pp.user_id = (select auth.uid())
  );
$$;

-- Who may edit a profile's public fields: its person, or a business owner/admin.
create or replace function private.can_manage_profile(p_profile_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.owns_personal_profile(p_profile_id)
      or private.has_business_role(p_profile_id, array['owner', 'admin']);
$$;

revoke all on function private.has_business_role(uuid, text[]) from public;
revoke all on function private.owns_personal_profile(uuid) from public;
revoke all on function private.can_manage_profile(uuid) from public;
grant execute on function private.has_business_role(uuid, text[]) to anon, authenticated;
grant execute on function private.owns_personal_profile(uuid) to anon, authenticated;
grant execute on function private.can_manage_profile(uuid) to anon, authenticated;

-- -----------------------------------------------------------------------------
-- Table privileges. Supabase grants ALL on new public tables to the API roles
-- by default; replace that with the minimum each role needs.
-- -----------------------------------------------------------------------------
revoke all on table public.categories, public.profiles, public.personal_profiles,
                    public.business_profiles, public.business_memberships
  from anon, authenticated;

grant select on table public.categories to anon, authenticated;
grant select on table public.profiles, public.personal_profiles, public.business_profiles to anon, authenticated;
grant select on table public.business_memberships to authenticated;

-- Column-level UPDATE: handle, kind, status, verification and ownership
-- columns are deliberately absent and can only change through audited flows.
grant update (display_name, bio, city, country_code) on table public.profiles to authenticated;
grant update (headline, skills, interests) on table public.personal_profiles to authenticated;
grant update (category_id, description, website, hours, service_areas, time_zone, currency)
  on table public.business_profiles to authenticated;

-- -----------------------------------------------------------------------------
-- Row-level security
-- -----------------------------------------------------------------------------
alter table public.categories           enable row level security;
alter table public.profiles             enable row level security;
alter table public.personal_profiles    enable row level security;
alter table public.business_profiles    enable row level security;
alter table public.business_memberships enable row level security;

create policy categories_select_active on public.categories
  for select to anon, authenticated
  using (is_active);

-- Public profiles are visible to everyone; a profile's own managers can also
-- see it while it is suspended or deactivated (to understand and appeal).
create policy profiles_select_visible on public.profiles
  for select to anon, authenticated
  using (
    (deleted_at is null and status = 'active')
    or private.can_manage_profile(id)
  );

create policy profiles_update_managed on public.profiles
  for update to authenticated
  using (deleted_at is null and private.can_manage_profile(id))
  with check (deleted_at is null and private.can_manage_profile(id));

-- Detail rows follow the visibility of their profile row (RLS on profiles
-- applies inside the subquery).
create policy personal_profiles_select_visible on public.personal_profiles
  for select to anon, authenticated
  using (exists (select 1 from public.profiles p where p.id = profile_id));

create policy personal_profiles_update_own on public.personal_profiles
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy business_profiles_select_visible on public.business_profiles
  for select to anon, authenticated
  using (exists (select 1 from public.profiles p where p.id = profile_id));

create policy business_profiles_update_admins on public.business_profiles
  for update to authenticated
  using (private.has_business_role(profile_id, array['owner', 'admin']))
  with check (private.has_business_role(profile_id, array['owner', 'admin']));

-- A user sees their own memberships; owners and admins see their team.
create policy business_memberships_select on public.business_memberships
  for select to authenticated
  using (
    user_id = (select auth.uid())
    or private.has_business_role(business_profile_id, array['owner', 'admin'])
  );

-- -----------------------------------------------------------------------------
-- RPC: is_handle_available(handle) → 'available' | 'invalid' | 'reserved' | 'taken'
-- Used for live validation during onboarding. Sees soft-deleted and suspended
-- profiles (which RLS would hide) so the answer is truthful.
-- -----------------------------------------------------------------------------
create or replace function public.is_handle_available(p_handle text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_handle  text := lower(btrim(p_handle));
  v_problem text;
begin
  if (select auth.uid()) is null then
    raise exception using errcode = '28000', message = 'not_authenticated';
  end if;
  v_problem := private.handle_problem(v_handle);
  if v_problem is not null then
    return v_problem;
  end if;
  if exists (select 1 from public.profiles p where p.handle = v_handle) then
    return 'taken';
  end if;
  return 'available';
end;
$$;

-- -----------------------------------------------------------------------------
-- RPC: create_personal_profile(...) → profiles row
-- Completes personal onboarding for the signed-in user. One per user.
-- -----------------------------------------------------------------------------
create or replace function public.create_personal_profile(
  p_handle       text,
  p_display_name text,
  p_headline     text default null,
  p_country_code text default null,
  p_city         text default null
)
returns public.profiles
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_handle  text := lower(btrim(p_handle));
  v_profile public.profiles;
begin
  if v_user_id is null then
    raise exception using errcode = '28000', message = 'not_authenticated';
  end if;
  if not exists (select 1 from auth.users u where u.id = v_user_id) then
    raise exception using errcode = '28000', message = 'not_authenticated';
  end if;
  if exists (select 1 from public.personal_profiles pp where pp.user_id = v_user_id) then
    raise exception using errcode = 'unique_violation', message = 'personal_profile_exists';
  end if;
  if exists (select 1 from public.profiles p where p.handle = v_handle) then
    raise exception using errcode = 'unique_violation', message = 'handle_taken';
  end if;

  insert into public.profiles (kind, handle, display_name, country_code, city)
  values ('personal', v_handle, btrim(p_display_name), upper(nullif(btrim(p_country_code), '')), nullif(btrim(p_city), ''))
  returning * into v_profile;

  insert into public.personal_profiles (profile_id, user_id, headline)
  values (v_profile.id, v_user_id, nullif(btrim(p_headline), ''));

  perform private.audit('profile.personal.created', v_profile.id, 'profile', v_profile.id,
                        jsonb_build_object('handle', v_handle));
  return v_profile;
exception
  -- Concurrent requests can pass the pre-checks; map the constraint to a stable error.
  when unique_violation then
    if sqlerrm in ('personal_profile_exists', 'handle_taken') then
      raise;
    elsif sqlerrm like '%profiles_handle_key%' then
      raise exception using errcode = 'unique_violation', message = 'handle_taken';
    else
      raise exception using errcode = 'unique_violation', message = 'personal_profile_exists';
    end if;
end;
$$;

-- -----------------------------------------------------------------------------
-- RPC: create_business_profile(...) → profiles row
-- Creates the profile, its business details and the caller's owner membership
-- in one transaction. Requires a personal profile (PRD §3: a business is always
-- run by identifiable people).
-- -----------------------------------------------------------------------------
create or replace function public.create_business_profile(
  p_handle       text,
  p_display_name text,
  p_category_id  uuid default null,
  p_description  text default null,
  p_country_code text default null,
  p_city         text default null,
  p_time_zone    text default 'Africa/Lagos',
  p_currency     text default 'NGN'
)
returns public.profiles
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  -- Abuse guard: a single account cannot mint unlimited businesses.
  c_max_owned_businesses constant integer := 10;
  v_user_id uuid := (select auth.uid());
  v_handle  text := lower(btrim(p_handle));
  v_profile public.profiles;
begin
  if v_user_id is null then
    raise exception using errcode = '28000', message = 'not_authenticated';
  end if;
  if not exists (select 1 from public.personal_profiles pp where pp.user_id = v_user_id) then
    raise exception using errcode = 'P0001', message = 'personal_profile_required';
  end if;
  if (select count(*) from public.business_memberships m
      where m.user_id = v_user_id and m.role = 'owner' and m.status = 'active') >= c_max_owned_businesses then
    raise exception using errcode = 'P0001', message = 'business_limit_reached';
  end if;
  if p_category_id is not null
     and not exists (select 1 from public.categories c where c.id = p_category_id and c.is_active) then
    raise exception using errcode = 'foreign_key_violation', message = 'invalid_category';
  end if;
  if exists (select 1 from public.profiles p where p.handle = v_handle) then
    raise exception using errcode = 'unique_violation', message = 'handle_taken';
  end if;

  insert into public.profiles (kind, handle, display_name, country_code, city)
  values ('business', v_handle, btrim(p_display_name), upper(nullif(btrim(p_country_code), '')), nullif(btrim(p_city), ''))
  returning * into v_profile;

  insert into public.business_profiles (profile_id, category_id, description, time_zone, currency, created_by_user_id)
  values (v_profile.id, p_category_id, nullif(btrim(p_description), ''),
          coalesce(nullif(btrim(p_time_zone), ''), 'Africa/Lagos'),
          upper(coalesce(nullif(btrim(p_currency), ''), 'NGN')),
          v_user_id);

  insert into public.business_memberships (business_profile_id, user_id, role, status)
  values (v_profile.id, v_user_id, 'owner', 'active');

  perform private.audit('profile.business.created', v_profile.id, 'profile', v_profile.id,
                        jsonb_build_object('handle', v_handle));
  return v_profile;
exception
  when unique_violation then
    if sqlerrm = 'handle_taken' or sqlerrm like '%profiles_handle_key%' then
      raise exception using errcode = 'unique_violation', message = 'handle_taken';
    end if;
    raise;
end;
$$;

-- -----------------------------------------------------------------------------
-- RPC: my_profiles() → every profile the signed-in user can act as.
-- Powers the profile switcher: personal profile first, then businesses.
-- -----------------------------------------------------------------------------
create or replace function public.my_profiles()
returns table (
  profile_id   uuid,
  kind         text,
  handle       text,
  display_name text,
  status       text,
  role         text
)
language sql
stable
security definer
set search_path = ''
as $$
  select x.id, x.kind, x.handle, x.display_name, x.status, x.role
  from (
    select p.id, p.kind, p.handle, p.display_name, p.status, 'self'::text as role, 0 as sort_group
    from public.personal_profiles pp
    join public.profiles p on p.id = pp.profile_id
    where pp.user_id = (select auth.uid()) and p.deleted_at is null
    union all
    select p.id, p.kind, p.handle, p.display_name, p.status, m.role, 1
    from public.business_memberships m
    join public.profiles p on p.id = m.business_profile_id
    where m.user_id = (select auth.uid()) and m.status = 'active' and p.deleted_at is null
  ) x
  order by x.sort_group, lower(x.display_name), x.id;
$$;

-- RPCs are for signed-in users only.
revoke all on function public.is_handle_available(text) from public, anon;
revoke all on function public.create_personal_profile(text, text, text, text, text) from public, anon;
revoke all on function public.create_business_profile(text, text, uuid, text, text, text, text, text) from public, anon;
revoke all on function public.my_profiles() from public, anon;
grant execute on function public.is_handle_available(text) to authenticated;
grant execute on function public.create_personal_profile(text, text, text, text, text) to authenticated;
grant execute on function public.create_business_profile(text, text, uuid, text, text, text, text, text) to authenticated;
grant execute on function public.my_profiles() to authenticated;
