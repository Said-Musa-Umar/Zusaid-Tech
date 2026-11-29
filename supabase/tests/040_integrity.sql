begin;

do $$
declare
  u_amina uuid := tests.create_user('amina@test.zusaid.local');
  u_bello uuid := tests.create_user('bello@test.zusaid.local');
  u_dayo  uuid := tests.create_user('dayo@test.zusaid.local');
  p_amina uuid; biz uuid; p_dayo uuid;
begin
  perform tests.as_user(u_amina);
  p_amina := (public.create_personal_profile('amina', 'Amina')).id;
  biz := (public.create_business_profile('amina_kitchen', 'Amina Kitchen')).id;
  perform tests.as_user(u_dayo);
  p_dayo := (public.create_personal_profile('dayo', 'Dayo')).id;
  perform tests.as_owner();

  -- Kind pinning: detail rows can only attach to a profile of the right kind.
  perform tests.throws(format($q$ insert into public.personal_profiles (profile_id, user_id) values (%L, %L) $q$, biz, u_bello),
                       '%personal_profiles_profile_fk%', 'integrity: personal details cannot attach to a business profile');
  perform tests.throws(format($q$ insert into public.business_profiles (profile_id, created_by_user_id) values (%L, %L) $q$, p_amina, u_amina),
                       '%business_profiles_profile_fk%', 'integrity: business details cannot attach to a personal profile');
  perform tests.throws(format($q$ update public.profiles set kind = 'business' where id = %L $q$, p_amina),
                       '%personal_profiles_profile_fk%', 'integrity: a profile''s kind cannot change once it has details');

  -- One owner per business.
  perform tests.throws(format($q$ insert into public.business_memberships (business_profile_id, user_id, role) values (%L, %L, 'owner') $q$, biz, u_bello),
                       '%business_memberships_one_owner_idx%', 'integrity: a business has at most one active owner');
  perform tests.throws(format($q$ insert into public.business_memberships (business_profile_id, user_id, role) values (%L, %L, 'superadmin') $q$, biz, u_bello),
                       '%business_memberships_role_check%', 'integrity: unknown roles are rejected');

  -- Handle checks also apply to privileged writes (trigger, not just the RPC).
  perform tests.throws($q$ insert into public.profiles (kind, handle, display_name) values ('personal', 'Mixed_Case', 'X') $q$,
                       'handle_invalid', 'integrity: trigger rejects non-normalised handles from any writer');
  perform tests.throws($q$ insert into public.profiles (kind, handle, display_name) values ('personal', 'admin', 'X') $q$,
                       'handle_reserved', 'integrity: trigger rejects reserved handles from any writer');

  -- updated_at is maintained.
  update public.profiles set updated_at = '2000-01-01' where id = p_amina;
  update public.profiles set bio = 'touch' where id = p_amina;
  perform tests.ok((select updated_at > '2000-01-02' from public.profiles where id = p_amina),
                   'integrity: updated_at refreshed on update');

  -- Account deletion.
  delete from auth.users where id = u_dayo;
  perform tests.ok(not exists (select 1 from public.profiles where id = p_dayo),
                   'deletion: deleting an account with no business removes its profile');
  perform tests.throws(format($q$ delete from auth.users where id = %L $q$, u_amina),
                       '%violates foreign key constraint%', 'deletion: an account that owns a business cannot be deleted silently');
end;
$$;

rollback;
