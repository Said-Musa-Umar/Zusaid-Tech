-- =============================================================================
-- Zusaid · Migration 0003 · Stable error keys for every onboarding input
--
-- Before this migration, invalid display names, cities, country codes etc.
-- surfaced as raw check-constraint messages ("new row for relation ...").
-- Clients must never parse free text (CLAUDE.md), so RPCs now translate
-- constraint violations into stable keys, using the structured CONSTRAINT_NAME
-- diagnostic rather than the message text.
--
-- Keys are mirrored in packages/domain/src/errors.ts; a test fails if the two
-- drift apart.
-- =============================================================================

create or replace function private.raise_for_constraint(p_constraint text)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_key text := case p_constraint
    when 'profiles_display_name_check'        then 'display_name_invalid'
    when 'profiles_country_code_check'        then 'country_code_invalid'
    when 'profiles_city_check'                then 'city_invalid'
    when 'profiles_bio_check'                 then 'bio_invalid'
    when 'personal_profiles_headline_check'   then 'headline_invalid'
    when 'business_profiles_description_check' then 'description_invalid'
    when 'business_profiles_currency_check'   then 'currency_invalid'
    else 'input_invalid'
  end;
begin
  raise exception using errcode = 'check_violation', message = v_key,
    detail = format('Constraint %s rejected the input.', coalesce(p_constraint, 'unknown'));
end;
$$;

revoke all on function private.raise_for_constraint(text) from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- create_personal_profile: unchanged behaviour + mapped check violations.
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
  v_user_id    uuid := (select auth.uid());
  v_handle     text := lower(btrim(p_handle));
  v_profile    public.profiles;
  v_constraint text;
  v_message    text;
  v_column     text;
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
  when unique_violation then
    if sqlerrm in ('personal_profile_exists', 'handle_taken') then
      raise;
    elsif sqlerrm like '%profiles_handle_key%' then
      raise exception using errcode = 'unique_violation', message = 'handle_taken';
    else
      raise exception using errcode = 'unique_violation', message = 'personal_profile_exists';
    end if;
  when check_violation then
    get stacked diagnostics v_constraint = constraint_name, v_message = message_text;
    if v_message in ('handle_invalid', 'handle_reserved') then
      raise;
    end if;
    perform private.raise_for_constraint(v_constraint);
  when not_null_violation then
    get stacked diagnostics v_column = column_name;
    perform private.raise_for_constraint(case v_column when 'display_name' then 'profiles_display_name_check' end);
end;
$$;

-- -----------------------------------------------------------------------------
-- create_business_profile: unchanged behaviour + mapped check violations.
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
  c_max_owned_businesses constant integer := 10;
  v_user_id    uuid := (select auth.uid());
  v_handle     text := lower(btrim(p_handle));
  v_profile    public.profiles;
  v_constraint text;
  v_message    text;
  v_column     text;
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
  when check_violation then
    get stacked diagnostics v_constraint = constraint_name, v_message = message_text;
    if v_message in ('handle_invalid', 'handle_reserved', 'invalid_time_zone') then
      raise;
    end if;
    perform private.raise_for_constraint(v_constraint);
  when not_null_violation then
    get stacked diagnostics v_column = column_name;
    perform private.raise_for_constraint(case v_column when 'display_name' then 'profiles_display_name_check' end);
end;
$$;

-- CREATE OR REPLACE keeps existing grants; restated for clarity and safety.
revoke all on function public.create_personal_profile(text, text, text, text, text) from public, anon;
revoke all on function public.create_business_profile(text, text, uuid, text, text, text, text, text) from public, anon;
grant execute on function public.create_personal_profile(text, text, text, text, text) to authenticated;
grant execute on function public.create_business_profile(text, text, uuid, text, text, text, text, text) to authenticated;
