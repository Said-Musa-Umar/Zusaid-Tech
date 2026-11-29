begin;

do $$
declare
  u_amina uuid := tests.create_user('amina@test.zusaid.local');
  u_bello uuid := tests.create_user('bello@test.zusaid.local');
  v_personal public.profiles;
  v_business public.profiles;
  v_count integer;
  v_rows record;
  v_cat uuid;
  v_retired uuid;
begin
  -- Arrange: one active and one inactive category (staff-managed reference data).
  insert into public.categories (slug, name) values ('food-and-drink', 'Food & Drink') returning id into v_cat;
  insert into public.categories (slug, name, is_active) values ('retired-category', 'Retired', false) returning id into v_retired;

  -- Personal onboarding ---------------------------------------------------------
  perform tests.as_anon();
  perform tests.throws($q$ select public.create_personal_profile('anon_user', 'Anon') $q$,
                       '%permission denied%', 'onboarding: anon cannot create a profile');

  perform tests.as_user(u_amina);
  perform tests.throws($q$ select public.create_business_profile('amina_kitchen', 'Amina Kitchen') $q$,
                       'personal_profile_required', 'onboarding: business requires a personal profile first');

  v_personal := public.create_personal_profile('  Amina ', '  Amina Yusuf  ', 'Caterer', 'ng', 'Kano');
  perform tests.ok(v_personal.kind = 'personal', 'onboarding: personal profile has kind personal');
  perform tests.ok(v_personal.handle = 'amina', 'onboarding: handle normalised');
  perform tests.ok(v_personal.display_name = 'Amina Yusuf', 'onboarding: display name trimmed');
  perform tests.ok(v_personal.country_code = 'NG', 'onboarding: country code upper-cased');
  perform tests.ok(v_personal.city = 'Kano', 'onboarding: city stored');
  perform tests.ok((select headline from public.personal_profiles where profile_id = v_personal.id) = 'Caterer',
                   'onboarding: headline stored on personal detail row');

  perform tests.throws($q$ select public.create_personal_profile('amina_two', 'Amina again') $q$,
                       'personal_profile_exists', 'onboarding: only one personal profile per user');

  perform tests.as_user(u_bello);
  perform tests.throws($q$ select public.create_personal_profile('AMINA', 'Bello') $q$,
                       'handle_taken', 'onboarding: duplicate handle rejected with stable error');
  perform tests.throws($q$ select public.create_personal_profile('support', 'Bello') $q$,
                       'handle_reserved', 'onboarding: reserved handle rejected');
  perform tests.throws($q$ select public.create_personal_profile('b', 'Bello') $q$,
                       'handle_invalid', 'onboarding: invalid handle rejected');
  perform tests.throws($q$ select public.create_personal_profile('bello', '   ') $q$,
                       '%display_name%', 'onboarding: blank display name rejected');
  perform tests.throws($q$ select public.create_personal_profile('bello', 'Bello', null, 'Nigeria') $q$,
                       '%country_code%', 'onboarding: non ISO country code rejected');

  -- Business creation -----------------------------------------------------------
  perform tests.as_user(u_amina);
  perform tests.throws(format($q$ select public.create_business_profile('amina_kitchen', 'Amina Kitchen', %L) $q$, v_retired),
                       'invalid_category', 'business: inactive category rejected');
  perform tests.throws($q$ select public.create_business_profile('amina_kitchen', 'Amina Kitchen', null, null, null, null, 'Mars/Olympus') $q$,
                       'invalid_time_zone', 'business: invalid time zone rejected');

  v_business := public.create_business_profile('Amina_Kitchen', 'Amina Kitchen', v_cat, 'Home-cooked meals', 'NG', 'Kano');
  perform tests.ok(v_business.kind = 'business', 'business: profile has kind business');
  perform tests.ok(v_business.handle = 'amina_kitchen', 'business: handle normalised');
  perform tests.ok((select time_zone || '/' || currency from public.business_profiles where profile_id = v_business.id)
                   = 'Africa/Lagos/NGN', 'business: launch-market defaults applied');
  perform tests.ok((select verification_level from public.business_profiles where profile_id = v_business.id) = 'none',
                   'business: starts unverified');
  perform tests.ok(exists (select 1 from public.business_memberships
                           where business_profile_id = v_business.id and user_id = u_amina
                             and role = 'owner' and status = 'active'),
                   'business: creator becomes the active owner');

  perform tests.throws($q$ select public.create_business_profile('amina', 'Clash') $q$,
                       'handle_taken', 'business: handles share one namespace with personal profiles');

  -- Profile switcher ---------------------------------------------------------------
  perform public.create_business_profile('amina_events', 'Amina Events');
  select count(*) into v_count from public.my_profiles();
  perform tests.ok(v_count = 3, 'switcher: lists personal + both businesses');
  select * into v_rows from public.my_profiles() limit 1;
  perform tests.ok(v_rows.kind = 'personal' and v_rows.role = 'self', 'switcher: personal profile listed first');
  perform tests.ok((select string_agg(handle, ',') from (select handle from public.my_profiles() offset 1) s)
                   = 'amina_events,amina_kitchen', 'switcher: businesses ordered by name');

  perform tests.as_user(u_bello);
  select count(*) into v_count from public.my_profiles();
  perform tests.ok(v_count = 0, 'switcher: a user without profiles sees none');

  -- Abuse guard -------------------------------------------------------------------
  perform tests.as_user(u_amina);
  for i in 3..10 loop
    perform public.create_business_profile('amina_biz_' || i, 'Amina Biz ' || i);
  end loop;
  perform tests.throws($q$ select public.create_business_profile('amina_biz_11', 'One too many') $q$,
                       'business_limit_reached', 'business: owner limit of 10 enforced');

  -- Audit trail -------------------------------------------------------------------
  perform tests.as_owner();
  perform tests.ok((select count(*) from private.audit_log
                    where actor_user_id = u_amina and action = 'profile.business.created') = 10,
                   'audit: every business creation is recorded with its actor');
  perform tests.ok(exists (select 1 from private.audit_log
                           where actor_user_id = u_amina and action = 'profile.personal.created'
                             and profile_id = v_personal.id),
                   'audit: personal onboarding is recorded');
end;
$$;

rollback;
