begin;

do $$
declare
  u uuid := tests.create_user('inputs@test.zusaid.local');
begin
  perform tests.as_user(u);

  -- Personal onboarding: every bad input yields a stable key, never raw constraint text.
  perform tests.throws($q$ select public.create_personal_profile('valid_one', '   ') $q$,
                       'display_name_invalid', 'keys: blank display name');
  perform tests.throws($q$ select public.create_personal_profile('valid_one', null) $q$,
                       'display_name_invalid', 'keys: null display name');
  perform tests.throws(format($q$ select public.create_personal_profile('valid_one', %L) $q$, repeat('x', 81)),
                       'display_name_invalid', 'keys: display name over 80 chars');
  perform tests.throws($q$ select public.create_personal_profile('valid_one', 'Ok', null, 'Nigeria') $q$,
                       'country_code_invalid', 'keys: non ISO country code');
  perform tests.throws(format($q$ select public.create_personal_profile('valid_one', 'Ok', null, 'NG', %L) $q$, repeat('k', 81)),
                       'city_invalid', 'keys: city over 80 chars');
  perform tests.throws(format($q$ select public.create_personal_profile('valid_one', 'Ok', %L) $q$, repeat('h', 121)),
                       'headline_invalid', 'keys: headline over 120 chars');
  perform tests.throws($q$ select public.create_personal_profile('settings', 'Ok') $q$,
                       'handle_reserved', 'keys: handle errors still pass through unchanged');

  -- A failed attempt leaves nothing behind (the whole RPC is one transaction).
  perform tests.as_owner();
  perform tests.ok(not exists (select 1 from public.profiles where handle = 'valid_one'),
                   'atomicity: failed onboarding leaves no partial profile');

  -- Business creation.
  perform tests.as_user(u);
  perform public.create_personal_profile('valid_one', 'Valid One');
  perform tests.throws(format($q$ select public.create_business_profile('valid_biz', 'Biz', null, %L) $q$, repeat('d', 2001)),
                       'description_invalid', 'keys: description over 2000 chars');
  perform tests.throws($q$ select public.create_business_profile('valid_biz', 'Biz', null, null, null, null, 'Africa/Lagos', 'naira') $q$,
                       'currency_invalid', 'keys: non ISO currency');
  perform tests.throws($q$ select public.create_business_profile('valid_biz', '') $q$,
                       'display_name_invalid', 'keys: blank business name');
  perform tests.throws($q$ select public.create_business_profile('valid_biz', 'Biz', null, null, null, null, 'Nowhere/City') $q$,
                       'invalid_time_zone', 'keys: time zone error passes through unchanged');

  perform tests.as_owner();
  perform tests.ok(not exists (select 1 from public.profiles where handle = 'valid_biz'),
                   'atomicity: failed business creation leaves no partial profile');
  perform tests.ok(not exists (select 1 from public.business_memberships m
                               join public.personal_profiles pp on pp.user_id = m.user_id
                               where pp.profile_id = (select id from public.profiles where handle = 'valid_one')),
                   'atomicity: failed business creation leaves no orphan membership');
end;
$$;

rollback;
