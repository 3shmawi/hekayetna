-- Tests for migration 0015_push_tokens.sql: a member reads and removes only
-- their own tokens, writes only through the functions, a phone that changes
-- account moves its token, at most 10 a member, and push_sent is server only.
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
    raise exception 'PUSH TOKENS TEST FAILED: %', p_msg;
  end if;
end $$;
grant execute on function pg_temp._assert(boolean, text) to authenticated, anon, service_role;

-- Runs [p_sql] and fails unless it is refused with one of [p_states].
create or replace function pg_temp._refused(p_sql text, p_states text[], p_msg text)
returns void language plpgsql as $$
declare
  v_state text;
begin
  begin
    execute p_sql;
  exception when others then
    get stacked diagnostics v_state = returned_sqlstate;
    if v_state = any (p_states) then return; end if;
    raise;
  end;
  raise exception 'PUSH TOKENS TEST FAILED: %', p_msg;
end $$;
grant execute on function pg_temp._refused(text, text[], text) to authenticated, anon, service_role;

insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at) values
  ('e1111111-1111-1111-1111-111111111111', 'authenticated', 'authenticated', 'p1@test.local', '', now(), now(), now()),
  ('e2222222-2222-2222-2222-222222222222', 'authenticated', 'authenticated', 'p2@test.local', '', now(), now(), now());

set local role authenticated;
set local "request.jwt.claims" = '{"sub":"e1111111-1111-1111-1111-111111111111"}';
select public.register_push_token('token-of-phone-one-0001', 'ios', 'ar', true);
select public.register_push_token('token-of-phone-one-0001', 'ios', 'en', false);
select pg_temp._assert(
  (select count(*) = 1 and bool_and(locale = 'en' and not show_names and user_id = 'e1111111-1111-1111-1111-111111111111')
   from public.push_tokens),
  'registering twice keeps one updated row');

select pg_temp._refused($q$select public.register_push_token('short', 'ios', 'en', false)$q$, '{22023}', 'short token accepted');
select pg_temp._refused($q$select public.register_push_token(repeat('x', 5000), 'ios', 'en', false)$q$, '{22023}', 'huge token accepted');
select pg_temp._refused($q$select public.register_push_token('token-of-phone-one-0002', 'web', 'en', false)$q$, '{22023}', 'bad platform accepted');
select pg_temp._refused($q$select public.register_push_token('token-of-phone-one-0002', 'ios', 'fr', false)$q$, '{22023}', 'bad locale accepted');
select pg_temp._refused($q$select public.register_push_token(null, 'ios', 'en', false)$q$, '{22023}', 'null token accepted');

-- Clients write only through the functions, and never see push_sent.
select pg_temp._refused(
  $q$insert into public.push_tokens (token, platform, locale) values ('token-direct-insert-01', 'ios', 'en')$q$,
  '{42501}', 'direct insert accepted');
select pg_temp._refused($q$update public.push_tokens set show_names = true$q$, '{42501}', 'direct update accepted');
select pg_temp._refused($q$select * from public.push_sent$q$, '{42501}', 'a member read push_sent');
select pg_temp._refused(
  $q$insert into public.push_sent (kind, subject_id, recipient_id) values ('new_story', gen_random_uuid(), 'e1111111-1111-1111-1111-111111111111')$q$,
  '{42501}', 'a member wrote push_sent');

-- Another member sees and changes nothing.
set local "request.jwt.claims" = '{"sub":"e2222222-2222-2222-2222-222222222222"}';
select pg_temp._assert((select count(*) = 0 from public.push_tokens), 'another member read a token');
delete from public.push_tokens;
select public.unregister_push_token('token-of-phone-one-0001');
reset role;
select pg_temp._assert((select count(*) = 1 from public.push_tokens), 'another member removed a token');

-- The same phone, signed in to the other account: the token moves.
set local role authenticated;
select public.register_push_token('token-of-phone-one-0001', 'ios', 'ar', false);
select pg_temp._assert((select count(*) = 1 from public.push_tokens), 'the token did not move to the new member');
set local "request.jwt.claims" = '{"sub":"e1111111-1111-1111-1111-111111111111"}';
select pg_temp._assert((select count(*) = 0 from public.push_tokens), 'the old member still holds the token');

-- At most 10 phones; the oldest go.
do $$
begin
  for i in 1..12 loop
    perform public.register_push_token('token-number-' || lpad(i::text, 6, '0'), 'android', 'en', false);
  end loop;
end $$;
select pg_temp._assert((select count(*) = 10 from public.push_tokens), 'the cap is not 10');
select pg_temp._assert(
  (select count(*) = 0 from public.push_tokens where token in ('token-number-000001', 'token-number-000002')),
  'the oldest were not dropped');

-- Own rows can be removed.
select public.unregister_push_token('token-number-000012');
delete from public.push_tokens where token = 'token-number-000011';
select pg_temp._assert((select count(*) = 8 from public.push_tokens), 'own rows not removed');

-- anon: nothing.
set local role anon;
set local "request.jwt.claims" = '{}';
select pg_temp._refused($q$select * from public.push_tokens$q$, '{42501}', 'anon read push_tokens');
select pg_temp._refused($q$select * from public.push_sent$q$, '{42501}', 'anon read push_sent');
select pg_temp._refused($q$delete from public.push_tokens$q$, '{42501}', 'anon deleted tokens');
select pg_temp._refused($q$select public.register_push_token('token-from-nobody-001', 'ios', 'en', false)$q$, '{42501}', 'anon registered');
select pg_temp._refused($q$select public.unregister_push_token('token-number-000010')$q$, '{42501}', 'anon unregistered');

-- The server claims a message once.
set local role service_role;
insert into public.push_sent (kind, subject_id, recipient_id)
values ('new_story', 'f0000000-0000-0000-0000-000000000001', 'e1111111-1111-1111-1111-111111111111');
select pg_temp._refused(
  $q$insert into public.push_sent (kind, subject_id, recipient_id) values ('new_story', 'f0000000-0000-0000-0000-000000000001', 'e1111111-1111-1111-1111-111111111111')$q$,
  '{23505}', 'the same message claimed twice');
select pg_temp._refused(
  $q$insert into public.push_sent (kind, subject_id, recipient_id) values ('other', gen_random_uuid(), 'e1111111-1111-1111-1111-111111111111')$q$,
  '{23514}', 'unknown kind accepted');
reset role;

-- Deleting the account takes its tokens and claims with it.
delete from auth.users where id = 'e1111111-1111-1111-1111-111111111111';
select pg_temp._assert(
  (select count(*) = 0 from public.push_tokens where user_id = 'e1111111-1111-1111-1111-111111111111'),
  'tokens outlived the account');
select pg_temp._assert((select count(*) = 0 from public.push_sent), 'claims outlived the account');

select extensions.ok(true, 'push tokens suite: all assertion groups passed');
select extensions.finish();
rollback;
