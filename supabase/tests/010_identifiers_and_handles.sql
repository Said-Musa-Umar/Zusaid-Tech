begin;

do $$
declare
  a uuid; b uuid;
  u uuid := tests.create_user('handles@test.zusaid.local');
begin
  -- UUID v7 ------------------------------------------------------------------
  a := private.uuid_generate_v7();
  perform pg_sleep(0.002);
  b := private.uuid_generate_v7();
  perform tests.ok(substr(a::text, 15, 1) = '7', 'uuid v7: version nibble is 7');
  perform tests.ok(substr(a::text, 20, 1) in ('8', '9', 'a', 'b'), 'uuid v7: RFC 9562 variant bits');
  perform tests.ok(a < b, 'uuid v7: ids generated later sort later');

  -- Handle availability (as a signed-in user) --------------------------------
  perform tests.as_user(u);
  perform tests.ok(public.is_handle_available('amina_foods') = 'available', 'handle: valid unused handle is available');
  perform tests.ok(public.is_handle_available('  Amina_Foods ') = 'available', 'handle: input is trimmed and lower-cased');
  perform tests.ok(public.is_handle_available('ab') = 'invalid', 'handle: shorter than 3 is invalid');
  perform tests.ok(public.is_handle_available(repeat('a', 31)) = 'invalid', 'handle: longer than 30 is invalid');
  perform tests.ok(public.is_handle_available('_amina') = 'invalid', 'handle: leading underscore is invalid');
  perform tests.ok(public.is_handle_available('amina_') = 'invalid', 'handle: trailing underscore is invalid');
  perform tests.ok(public.is_handle_available('ami__na') = 'invalid', 'handle: double underscore is invalid');
  perform tests.ok(public.is_handle_available('amina.foods') = 'invalid', 'handle: punctuation other than _ is invalid');
  perform tests.ok(public.is_handle_available('123456') = 'invalid', 'handle: purely numeric is invalid');
  perform tests.ok(public.is_handle_available('settings') = 'reserved', 'handle: route names are reserved');
  perform tests.ok(public.is_handle_available('zusaid_support') = 'reserved', 'handle: anything containing "zusaid" is reserved');
  perform tests.ok(public.is_handle_available(null) = 'invalid', 'handle: null is invalid');

  perform public.create_personal_profile('amina_foods', 'Amina');
  perform tests.ok(public.is_handle_available('AMINA_FOODS') = 'taken', 'handle: existing handle is taken (case-insensitive)');

  -- Anonymous callers cannot probe handles (enumeration guard).
  perform tests.as_anon();
  perform tests.throws($q$ select public.is_handle_available('anything') $q$,
                       '%permission denied%', 'handle: anon cannot call is_handle_available');
end;
$$;

rollback;
