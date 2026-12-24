-- Tests for migration 0013_person_dates.sql: dates are optional, can't be in
-- the future or out of order, the mercy line defaults to on, and persons keep
-- their member-only access.
-- Run in CI:  supabase test db
-- Every check raises on failure; the suite runs in one transaction and rolls
-- back.

begin;

create schema if not exists extensions;
do $setup$
begin
  if exists (select 1 from pg_available_extensions where name = 'pgtap') then
    execute 'create extension if not exists pgtap with schema extensions';
  else
    execute $f$create or replace function extensions.plan(n integer)
      returns void language plpgsql as $b$ begin end $b$$f$;
    execute $f$create or replace function extensions.ok(cond boolean, msg text)
      returns void language plpgsql as $b$
      begin
        if not coalesce(cond, false) then
          raise exception 'not ok - %', msg;
        end if;
      end $b$$f$;
    execute $f$create or replace function extensions.finish()
      returns setof text language sql as $b$ select null::text where false $b$$f$;
  end if;
end $setup$;

select extensions.plan(1);

create or replace function pg_temp._assert(p_cond boolean, p_msg text)
returns void language plpgsql as $$
begin
  if not coalesce(p_cond, false) then
    raise exception 'PERSON DATES TEST FAILED: %', p_msg;
  end if;
end $$;
grant execute on function pg_temp._assert(boolean, text) to authenticated, anon;

-- Runs [p_sql] and fails unless a check refuses it.
create or replace function pg_temp._refused(p_sql text, p_msg text)
returns void language plpgsql as $$
begin
  execute p_sql;
  raise exception 'PERSON DATES TEST FAILED: %', p_msg;
exception when check_violation then null;
end $$;
grant execute on function pg_temp._refused(text, text) to authenticated, anon;

insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at) values
  ('a1111111-1111-1111-1111-111111111111', 'authenticated', 'authenticated', 'd1@test.local', '', now(), now(), now()),
  ('a3333333-3333-3333-3333-333333333333', 'authenticated', 'authenticated', 'd3@test.local', '', now(), now(), now());

create temp table _ids (key text primary key, id uuid);
grant all on _ids to authenticated;

set local role authenticated;
set local "request.jwt.claims" = '{"sub":"a1111111-1111-1111-1111-111111111111"}';
insert into _ids values ('space', public.create_family_space('Dates Family'));

-- An app that doesn't know the columns still adds a person.
insert into public.persons (id, space_id, full_name, created_by) values
  ('c0000000-0000-0000-0000-0000000000a1', (select id from _ids where key = 'space'), 'Giddu', 'a1111111-1111-1111-1111-111111111111');
select pg_temp._assert(
  (select birth_date is null and death_date is null and show_mercy_line
   from public.persons where id = 'c0000000-0000-0000-0000-0000000000a1'),
  'dates default to null, the mercy line to on');

update public.persons
  set birth_date = '1934-03-01', death_date = '2021-02-28', show_mercy_line = false
  where id = 'c0000000-0000-0000-0000-0000000000a1';
select pg_temp._assert(
  (select birth_date = '1934-03-01' and death_date = '2021-02-28' and not show_mercy_line
   from public.persons where id = 'c0000000-0000-0000-0000-0000000000a1'),
  'the dates and the switch are stored');

select pg_temp._refused(
  $q$update public.persons set death_date = '1933-01-01' where id = 'c0000000-0000-0000-0000-0000000000a1'$q$,
  'passing before birth accepted');
select pg_temp._refused(
  $q$update public.persons set death_date = current_date + 2 where id = 'c0000000-0000-0000-0000-0000000000a1'$q$,
  'future date of passing accepted');
select pg_temp._refused(
  $q$update public.persons set birth_date = current_date + 30, death_date = null where id = 'c0000000-0000-0000-0000-0000000000a1'$q$,
  'future birthday accepted');
select pg_temp._refused(
  $q$insert into public.persons (space_id, full_name, created_by, death_date) values ((select id from _ids where key = 'space'), 'X', 'a1111111-1111-1111-1111-111111111111', current_date + 5)$q$,
  'future date accepted on insert');
-- Tomorrow is allowed (time zones).
update public.persons set death_date = current_date + 1 where id = 'c0000000-0000-0000-0000-0000000000a1';
update public.persons set death_date = null, birth_date = null where id = 'c0000000-0000-0000-0000-0000000000a1';

-- Someone outside the family can neither read nor change them.
set local "request.jwt.claims" = '{"sub":"a3333333-3333-3333-3333-333333333333"}';
select pg_temp._assert(
  (select count(*) from public.persons where id = 'c0000000-0000-0000-0000-0000000000a1') = 0,
  'an outsider can read the person');
update public.persons set death_date = '2000-01-01' where id = 'c0000000-0000-0000-0000-0000000000a1';
set local "request.jwt.claims" = '{"sub":"a1111111-1111-1111-1111-111111111111"}';
select pg_temp._assert(
  (select death_date from public.persons where id = 'c0000000-0000-0000-0000-0000000000a1') is null,
  'an outsider changed the date');

-- anon sees nothing.
set local role anon;
set local "request.jwt.claims" = '{}';
do $$
begin
  perform pg_temp._assert((select count(*) from public.persons) = 0, 'anon read persons');
exception when insufficient_privilege then null;
end $$;

select extensions.ok(true, 'person dates suite: all assertion groups passed');
select extensions.finish();
rollback;
