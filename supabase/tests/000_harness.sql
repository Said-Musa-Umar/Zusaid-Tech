-- =============================================================================
-- Test harness: tiny assertion + identity-switching helpers.
-- Each numbered test file runs inside BEGIN … ROLLBACK, so tests never leave
-- data behind and can run in any order. Any failed assertion raises and stops
-- the run (psql is invoked with ON_ERROR_STOP=1).
-- =============================================================================

drop schema if exists tests cascade;
create schema tests;
grant usage on schema tests to anon, authenticated, service_role;

-- Create an auth user (as Supabase Auth would on sign-up) and return its id.
create function tests.create_user(p_email text)
returns uuid
language sql
security definer
set search_path = ''
as $$
  insert into auth.users (email) values (p_email) returning id;
$$;

-- Act as a signed-in user for the rest of the transaction.
create function tests.as_user(p_user_id uuid)
returns void
language plpgsql
as $$
begin
  perform set_config('request.jwt.claims',
                     json_build_object('sub', p_user_id, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end;
$$;

-- Act as an anonymous visitor.
create function tests.as_anon()
returns void
language plpgsql
as $$
begin
  perform set_config('request.jwt.claims', '', true);
  execute 'set local role anon';
end;
$$;

-- Back to the superuser test runner (bypasses RLS; for arranging data).
create function tests.as_owner()
returns void
language plpgsql
as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '', true);
end;
$$;

create function tests.ok(p_condition boolean, p_description text)
returns void
language plpgsql
as $$
begin
  if coalesce(p_condition, false) then
    raise notice 'ok - %', p_description;
  else
    raise exception 'FAIL - %', p_description;
  end if;
end;
$$;

-- Assert that a statement raises an error whose message matches p_pattern (LIKE).
create function tests.throws(p_sql text, p_pattern text, p_description text)
returns void
language plpgsql
as $$
begin
  begin
    execute p_sql;
  exception when others then
    if sqlerrm like p_pattern then
      raise notice 'ok - % (raised: %)', p_description, sqlerrm;
      return;
    end if;
    raise exception 'FAIL - % (expected error like "%", got "%")', p_description, p_pattern, sqlerrm;
  end;
  raise exception 'FAIL - % (expected error like "%", but statement succeeded)', p_description, p_pattern;
end;
$$;

-- Number of rows a DML statement touched (RLS-filtered rows count as 0).
create function tests.affected(p_sql text)
returns integer
language plpgsql
as $$
declare
  v_count integer;
begin
  execute p_sql;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

grant execute on all functions in schema tests to anon, authenticated, service_role;
