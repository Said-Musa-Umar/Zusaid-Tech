begin;
do $$
declare u uuid := tests.create_user('cats@test.zusaid.local'); v_leaf uuid; v_n integer;
begin
  perform tests.as_anon();
  perform tests.ok((select count(*) from public.categories where parent_id is null) = 4, 'categories: four launch sectors visible to visitors');
  perform tests.ok((select count(*) from public.categories where parent_id is not null) = 17, 'categories: sub-categories seeded');
  perform tests.ok(not exists (select 1 from public.categories c join public.categories p on p.id = c.parent_id where p.parent_id is not null),
                   'categories: taxonomy is two levels deep');
  select id into v_leaf from public.categories where slug = 'catering-events';
  perform tests.as_user(u);
  perform public.create_personal_profile('cat_owner', 'Cat Owner', null, 'NG', 'Kano');
  perform tests.ok((public.create_business_profile('cat_biz', 'Cat Biz', v_leaf, null, 'NG', 'Kano')).kind = 'business',
                   'categories: a business can pick a seeded category');
end $$;
rollback;
