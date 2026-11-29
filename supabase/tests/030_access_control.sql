begin;

do $$
declare
  u_amina uuid := tests.create_user('amina@test.zusaid.local');
  u_bello uuid := tests.create_user('bello@test.zusaid.local');
  u_chidi uuid := tests.create_user('chidi@test.zusaid.local');
  p_amina uuid; p_bello uuid; biz_amina uuid; biz_bello uuid;
begin
  -- Arrange --------------------------------------------------------------------
  perform tests.as_user(u_amina);
  p_amina := (public.create_personal_profile('amina', 'Amina')).id;
  biz_amina := (public.create_business_profile('amina_kitchen', 'Amina Kitchen')).id;

  perform tests.as_user(u_bello);
  p_bello := (public.create_personal_profile('bello', 'Bello')).id;
  biz_bello := (public.create_business_profile('bello_tech', 'Bello Tech')).id;

  perform tests.as_owner();
  -- Chidi is an editor on Amina's business (team roles arrive in Release 2;
  -- arranged directly here to prove role checks).
  insert into public.business_memberships (business_profile_id, user_id, role) values (biz_amina, u_chidi, 'editor');

  -- Public visibility ------------------------------------------------------------
  perform tests.as_anon();
  perform tests.ok((select count(*) from public.profiles) = 4, 'anon: sees all active profiles');
  perform tests.ok((select count(*) from public.business_profiles) = 2, 'anon: sees business details of active profiles');
  perform tests.ok((select count(*) from public.personal_profiles) = 2, 'anon: sees personal details of active profiles');
  perform tests.throws($q$ select count(*) from public.business_memberships $q$,
                       '%permission denied%', 'anon: cannot read team memberships at all');
  perform tests.throws($q$ update public.profiles set display_name = 'x' $q$,
                       '%permission denied%', 'anon: cannot update profiles');

  -- Suspended profiles disappear from public view but not from their owner.
  perform tests.as_owner();
  update public.profiles set status = 'suspended' where id = biz_bello;

  perform tests.as_anon();
  perform tests.ok(not exists (select 1 from public.profiles where id = biz_bello), 'suspended: hidden from anon');
  perform tests.ok(not exists (select 1 from public.business_profiles where profile_id = biz_bello),
                   'suspended: business details hidden too');
  perform tests.as_user(u_amina);
  perform tests.ok(not exists (select 1 from public.profiles where id = biz_bello), 'suspended: hidden from other users');
  perform tests.as_user(u_bello);
  perform tests.ok(exists (select 1 from public.profiles where id = biz_bello), 'suspended: still visible to its owner');
  perform tests.ok(tests.affected(format($q$ update public.profiles set bio = 'appeal' where id = %L $q$, biz_bello)) = 1,
                   'suspended: owner can still edit public fields');

  perform tests.as_owner();
  update public.profiles set deleted_at = now() where id = biz_bello;
  perform tests.as_user(u_bello);
  perform tests.ok(tests.affected(format($q$ update public.profiles set bio = 'x' where id = %L $q$, biz_bello)) = 0,
                   'soft-deleted: profile can no longer be edited');

  -- Editing own vs. others' profiles --------------------------------------------
  perform tests.as_user(u_amina);
  perform tests.ok(tests.affected(format($q$ update public.profiles set display_name = 'Amina Y.' where id = %L $q$, p_amina)) = 1,
                   'owner: can edit own personal profile');
  perform tests.ok(tests.affected(format($q$ update public.profiles set bio = 'We cook' where id = %L $q$, biz_amina)) = 1,
                   'owner: can edit own business profile');
  perform tests.ok(tests.affected(format($q$ update public.business_profiles set description = 'Meals' where profile_id = %L $q$, biz_amina)) = 1,
                   'owner: can edit own business details');
  perform tests.ok(tests.affected(format($q$ update public.personal_profiles set headline = 'Chef' where profile_id = %L $q$, p_amina)) = 1,
                   'owner: can edit own personal details');

  perform tests.ok(tests.affected(format($q$ update public.profiles set display_name = 'Hacked' where id = %L $q$, p_bello)) = 0,
                   'isolation: cannot edit another user''s personal profile');
  perform tests.ok(tests.affected(format($q$ update public.personal_profiles set headline = 'Hacked' where profile_id = %L $q$, p_bello)) = 0,
                   'isolation: cannot edit another user''s personal details');

  -- Protected columns -----------------------------------------------------------
  perform tests.throws(format($q$ update public.profiles set handle = 'new_handle' where id = %L $q$, p_amina),
                       '%permission denied%', 'columns: handle cannot be changed directly');
  perform tests.throws(format($q$ update public.profiles set kind = 'business' where id = %L $q$, p_amina),
                       '%permission denied%', 'columns: kind cannot be changed');
  perform tests.throws(format($q$ update public.profiles set status = 'active' where id = %L $q$, p_amina),
                       '%permission denied%', 'columns: status cannot be changed by users');
  perform tests.throws(format($q$ update public.business_profiles set verification_level = 'business' where profile_id = %L $q$, biz_amina),
                       '%permission denied%', 'columns: users cannot self-verify');
  perform tests.throws(format($q$ update public.personal_profiles set user_id = %L where profile_id = %L $q$, u_bello, p_amina),
                       '%permission denied%', 'columns: personal profile cannot be reassigned');

  -- No direct inserts or deletes ------------------------------------------------
  perform tests.throws($q$ insert into public.profiles (kind, handle, display_name) values ('personal', 'direct_insert', 'X') $q$,
                       '%permission denied%', 'writes: profiles cannot be inserted directly');
  perform tests.throws(format($q$ insert into public.business_memberships (business_profile_id, user_id, role) values (%L, %L, 'owner') $q$, biz_bello, u_amina),
                       '%permission denied%', 'writes: cannot add yourself to another business');
  perform tests.throws(format($q$ delete from public.profiles where id = %L $q$, p_amina),
                       '%permission denied%', 'writes: profiles cannot be hard-deleted by users');
  perform tests.throws($q$ insert into public.categories (slug, name) values ('spam', 'Spam') $q$,
                       '%permission denied%', 'writes: users cannot create categories');
  perform tests.throws($q$ select count(*) from private.audit_log $q$,
                       '%permission denied%', 'audit: users cannot read the audit log');

  -- Roles inside a business ------------------------------------------------------
  perform tests.as_user(u_chidi);
  perform tests.ok(tests.affected(format($q$ update public.profiles set bio = 'editor edit' where id = %L $q$, biz_amina)) = 0,
                   'roles: editor cannot change business profile settings');
  perform tests.ok(tests.affected(format($q$ update public.business_profiles set description = 'x' where profile_id = %L $q$, biz_amina)) = 0,
                   'roles: editor cannot change business details');
  perform tests.ok((select count(*) from public.business_memberships) = 1,
                   'roles: non-admin member sees only their own membership');

  perform tests.as_user(u_amina);
  perform tests.ok((select count(*) from public.business_memberships where business_profile_id = biz_amina) = 2,
                   'roles: owner sees the whole team');
  perform tests.ok(not exists (select 1 from public.business_memberships where business_profile_id = biz_bello),
                   'isolation: cannot see another business''s team');

  perform tests.as_owner();
  update public.business_memberships set role = 'admin' where user_id = u_chidi;
  perform tests.as_user(u_chidi);
  perform tests.ok(tests.affected(format($q$ update public.business_profiles set description = 'admin edit' where profile_id = %L $q$, biz_amina)) = 1,
                   'roles: admin can change business details');

  perform tests.as_owner();
  update public.business_memberships set status = 'removed' where user_id = u_chidi;
  perform tests.as_user(u_chidi);
  perform tests.ok(tests.affected(format($q$ update public.business_profiles set description = 'ex-admin' where profile_id = %L $q$, biz_amina)) = 0,
                   'roles: removed member loses access immediately');
end;
$$;

rollback;
