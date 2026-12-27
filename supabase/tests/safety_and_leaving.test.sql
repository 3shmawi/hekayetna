-- Tests for migration 0017_safety_and_leaving.sql: terms, reports, hiding a
-- member, leaving, and that an empty family is deleted with its data.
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
    raise exception 'RLS TEST FAILED: %', p_msg;
  end if;
end $$;
grant execute on function pg_temp._assert(boolean, text) to authenticated, anon;


create or replace function pg_temp._fails(p_sql text)
returns text language plpgsql as $$
begin
  execute p_sql;
  return 'no error';
exception when others then
  return sqlstate;
end $$;
grant execute on function pg_temp._fails(text) to authenticated, anon;

-- a owns family 1 with b and c in it; d is alone in family 2.
insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at)
select id::uuid, 'authenticated', 'authenticated', mail, '', now(), now(), now() from (values
  ('a7000000-0000-4000-8000-000000000001', 's1@test.local'),
  ('a7000000-0000-4000-8000-000000000002', 's2@test.local'),
  ('a7000000-0000-4000-8000-000000000003', 's3@test.local'),
  ('a7000000-0000-4000-8000-000000000004', 's4@test.local')) v(id, mail);
insert into public.family_spaces (id, name, created_by) values
  ('b7000000-0000-4000-8000-000000000001', 'One', 'a7000000-0000-4000-8000-000000000001'),
  ('b7000000-0000-4000-8000-000000000002', 'Two', 'a7000000-0000-4000-8000-000000000004');
insert into public.family_memberships (space_id, user_id, role, joined_at) values
  ('b7000000-0000-4000-8000-000000000001', 'a7000000-0000-4000-8000-000000000001', 'owner', now() - interval '3 days'),
  ('b7000000-0000-4000-8000-000000000001', 'a7000000-0000-4000-8000-000000000002', 'member', now() - interval '2 days'),
  ('b7000000-0000-4000-8000-000000000001', 'a7000000-0000-4000-8000-000000000003', 'member', now() - interval '1 day'),
  ('b7000000-0000-4000-8000-000000000002', 'a7000000-0000-4000-8000-000000000004', 'owner', now());
insert into public.persons (id, space_id, full_name, created_by) values
  ('c7000000-0000-4000-8000-000000000001', 'b7000000-0000-4000-8000-000000000001', 'Sitto', 'a7000000-0000-4000-8000-000000000001');
insert into public.stories (id, space_id, title, visibility, audio_path, created_by) values
  ('d7000000-0000-4000-8000-000000000001', 'b7000000-0000-4000-8000-000000000001', 'Shared', 'family', 'x', 'a7000000-0000-4000-8000-000000000002'),
  ('d7000000-0000-4000-8000-000000000002', 'b7000000-0000-4000-8000-000000000001', 'Private', 'private', 'y', 'a7000000-0000-4000-8000-000000000002'),
  ('d7000000-0000-4000-8000-000000000003', 'b7000000-0000-4000-8000-000000000001', 'By c', 'family', 'z', 'a7000000-0000-4000-8000-000000000003');
insert into public.photos (id, space_id, image_path, visibility, uploaded_by) values
  ('e7000000-0000-4000-8000-000000000001', 'b7000000-0000-4000-8000-000000000001', 'p', 'family', 'a7000000-0000-4000-8000-000000000002');

-- ---------- anon: nothing ----------
set local role anon;
select pg_temp._assert(pg_temp._fails('select * from public.terms_acceptances') = '42501', 'anon must not read terms');
select pg_temp._assert(pg_temp._fails('select * from public.member_blocks') = '42501', 'anon must not read blocks');
select pg_temp._assert(pg_temp._fails('select * from public.content_reports') = '42501', 'anon must not read reports');
select pg_temp._assert(pg_temp._fails($q$select public.report_content('story', 'd7000000-0000-4000-8000-000000000001', 'other')$q$) = '42501', 'anon must not report');

-- ---------- terms ----------
set local role authenticated;
set local "request.jwt.claims" = '{"sub":"a7000000-0000-4000-8000-000000000001"}';
insert into public.terms_acceptances (user_id, version) values ('a7000000-0000-4000-8000-000000000001', 1);
insert into public.terms_acceptances (user_id, version) values ('a7000000-0000-4000-8000-000000000001', 1) on conflict do nothing;
select pg_temp._assert((select count(*) from public.terms_acceptances) = 1, 'own acceptance is stored once');
select pg_temp._assert(pg_temp._fails($q$insert into public.terms_acceptances (user_id, version) values ('a7000000-0000-4000-8000-000000000002', 1)$q$) = '42501', 'no accepting for someone else');
select pg_temp._assert(pg_temp._fails($q$insert into public.terms_acceptances (user_id, version, accepted_at) values ('a7000000-0000-4000-8000-000000000001', 2, '2000-01-01')$q$) = '42501', 'the date is the server''s');
select pg_temp._assert(pg_temp._fails('update public.terms_acceptances set version = 3') = '42501', 'no editing');
select pg_temp._assert(pg_temp._fails('delete from public.terms_acceptances') = '42501', 'no deleting');
set local "request.jwt.claims" = '{"sub":"a7000000-0000-4000-8000-000000000002"}';
select pg_temp._assert((select count(*) from public.terms_acceptances) = 0, 'others'' acceptances are hidden');

-- ---------- hiding a member ----------
set local "request.jwt.claims" = '{"sub":"a7000000-0000-4000-8000-000000000001"}';
select pg_temp._assert((select count(*) from public.stories) = 2, 'a hears b''s and c''s shared stories');
select pg_temp._assert((select count(*) from public.photos) = 1, 'a sees b''s photo');
insert into public.member_blocks (user_id, blocked_user_id) values ('a7000000-0000-4000-8000-000000000001', 'a7000000-0000-4000-8000-000000000002');
select pg_temp._assert((select array_agg(title) from public.stories) = array['By c'], 'b''s story is hidden, c''s stays');
select pg_temp._assert((select count(*) from public.photos) = 0, 'b''s photo is hidden');
select pg_temp._assert(jsonb_array_length(public.sync_manifest('b7000000-0000-4000-8000-000000000001') -> 'stories') = 1, 'the manifest drops it too, so phones delete it');
select pg_temp._assert(pg_temp._fails($q$insert into public.member_blocks (user_id, blocked_user_id) values ('a7000000-0000-4000-8000-000000000001', 'a7000000-0000-4000-8000-000000000004')$q$) = '42501', 'only someone in the same family');
select pg_temp._assert(pg_temp._fails($q$insert into public.member_blocks (user_id, blocked_user_id) values ('a7000000-0000-4000-8000-000000000003', 'a7000000-0000-4000-8000-000000000002')$q$) = '42501', 'no hiding on someone''s behalf');
select pg_temp._assert(pg_temp._fails($q$insert into public.member_blocks (user_id, blocked_user_id) values ('a7000000-0000-4000-8000-000000000001', 'a7000000-0000-4000-8000-000000000001')$q$) <> 'no error', 'not yourself');
set local "request.jwt.claims" = '{"sub":"a7000000-0000-4000-8000-000000000002"}';
select pg_temp._assert((select count(*) from public.member_blocks) = 0, 'the hidden member can''t tell');
delete from public.member_blocks;
select pg_temp._assert((select count(*) from public.stories) = 3, 'b still sees their own and c''s');
set local "request.jwt.claims" = '{"sub":"a7000000-0000-4000-8000-000000000001"}';
select pg_temp._assert((select count(*) from public.member_blocks) = 1, 'b could not undo it');
delete from public.member_blocks where blocked_user_id = 'a7000000-0000-4000-8000-000000000002';
select pg_temp._assert((select count(*) from public.stories) = 2, 'undoing brings the story back');

-- ---------- reports ----------
select public.report_content('story', 'd7000000-0000-4000-8000-000000000001', 'privacy', '  My address is in it  ');
select public.report_content('story', 'd7000000-0000-4000-8000-000000000001', 'other');
select public.report_content('photo', 'e7000000-0000-4000-8000-000000000001', 'harmful');
select public.report_content('person', 'c7000000-0000-4000-8000-000000000001', 'privacy');
select public.report_content('member', 'a7000000-0000-4000-8000-000000000002', 'harassment');
select pg_temp._assert(pg_temp._fails($q$select public.report_content('story', 'd7000000-0000-4000-8000-000000000002', 'other')$q$) = 'P0002', 'a private story answers like a missing one');
select pg_temp._assert(pg_temp._fails($q$select public.report_content('story', 'd7000000-0000-4000-8000-0000000000ff', 'other')$q$) = 'P0002', 'a missing story');
select pg_temp._assert(pg_temp._fails($q$select public.report_content('member', 'a7000000-0000-4000-8000-000000000001', 'other')$q$) = 'P0002', 'not yourself');
select pg_temp._assert(pg_temp._fails($q$select public.report_content('member', 'a7000000-0000-4000-8000-000000000004', 'other')$q$) = 'P0002', 'not another family''s member');
select pg_temp._assert(pg_temp._fails($q$select public.report_content('family', 'd7000000-0000-4000-8000-000000000001', 'other')$q$) = '22023', 'unknown type');
select pg_temp._assert(pg_temp._fails($q$select public.report_content('story', 'd7000000-0000-4000-8000-000000000001', $x$'; drop table stories; --$x$)$q$) = '22023', 'unknown reason');
select pg_temp._assert(pg_temp._fails($q$select public.report_content('story', 'd7000000-0000-4000-8000-000000000001', null)$q$) = '22023', 'no reason');
select pg_temp._assert(pg_temp._fails($q$select public.report_content('story', 'd7000000-0000-4000-8000-000000000003', 'other', repeat('x', 501))$q$) = '22023', 'a note that is too long');
select pg_temp._assert(pg_temp._fails('select * from public.content_reports') = '42501', 'members can''t read reports');
select pg_temp._assert(pg_temp._fails($q$insert into public.content_reports (target_type, target_id, reason) values ('story', gen_random_uuid(), 'other')$q$) = '42501', 'no writing around the function');
select pg_temp._assert(pg_temp._fails('select public.open_report_count()') = '42501', 'the count is for the server');
reset role;
select pg_temp._assert(public.open_report_count() = 4, 'four open reports, the repeated one counted once');
select pg_temp._assert((select note = 'My address is in it' and reported_user_id = 'a7000000-0000-4000-8000-000000000002'
  from public.content_reports where target_type = 'story'), 'the note is trimmed and the creator is known');

-- ---------- leaving ----------
set local role authenticated;
select pg_temp._assert(pg_temp._fails($q$select public.leave_family_as('a7000000-0000-4000-8000-000000000002', 'b7000000-0000-4000-8000-000000000001')$q$) = '42501', 'nobody can make someone leave');
select pg_temp._assert(pg_temp._fails($q$select * from public.families_only_of_user('a7000000-0000-4000-8000-000000000004')$q$) = '42501', 'server only');
select pg_temp._assert(pg_temp._fails($q$select * from public.storage_objects_of_deleted_family('b7000000-0000-4000-8000-000000000001')$q$) = '42501', 'server only');
select pg_temp._assert(pg_temp._fails('select public.empty_family_count()') = '42501', 'server only');
reset role;
select pg_temp._assert(not public.leave_family_as('a7000000-0000-4000-8000-000000000001', 'b7000000-0000-4000-8000-000000000001'), 'the family stays while someone is in it');
select pg_temp._assert((select role from public.family_memberships where user_id = 'a7000000-0000-4000-8000-000000000002') = 'owner', 'the longest-standing member owns it now');
select pg_temp._assert((select count(*) from public.stories where space_id = 'b7000000-0000-4000-8000-000000000001') = 3, 'stories stay');
select pg_temp._assert(pg_temp._fails($q$select public.leave_family_as('a7000000-0000-4000-8000-000000000001', 'b7000000-0000-4000-8000-000000000001')$q$) = 'P0002', 'leaving twice');
select pg_temp._assert((select count(*) from public.families_only_of_user('a7000000-0000-4000-8000-000000000002')) = 0, 'c is still in it');

-- One leaves, the last one deletes their account.
select pg_temp._assert(not public.leave_family_as('a7000000-0000-4000-8000-000000000003', 'b7000000-0000-4000-8000-000000000001'), 'b is left');
select pg_temp._assert((select count(*) from public.families_only_of_user('a7000000-0000-4000-8000-000000000002')) = 1, 'b is the last one');
insert into storage.objects (bucket_id, name, owner) values
  ('story-audio', 'b7000000-0000-4000-8000-000000000001/a7000000-0000-4000-8000-000000000003/d7000000-0000-4000-8000-000000000003/a.m4a', 'a7000000-0000-4000-8000-000000000003');
select pg_temp._assert((select count(*) from public.storage_objects_of_deleted_family('b7000000-0000-4000-8000-000000000001')) = 0, 'no file is listed while the family exists');
delete from auth.users where id = 'a7000000-0000-4000-8000-000000000002';
select pg_temp._assert((select count(*) from public.family_spaces where id = 'b7000000-0000-4000-8000-000000000001') = 0, 'the family is gone');
select pg_temp._assert((select count(*) from public.persons where space_id = 'b7000000-0000-4000-8000-000000000001') = 0, 'and its tree');
select pg_temp._assert((select count(*) from public.stories where space_id = 'b7000000-0000-4000-8000-000000000001') = 0, 'and its stories');
select pg_temp._assert((select count(*) from public.storage_objects_of_deleted_family('b7000000-0000-4000-8000-000000000001')) = 1, 'its files are listed for removal');
select pg_temp._assert((select count(*) from public.content_reports) = 4, 'reports outlive what was reported');

-- The other family was never touched; its last member leaves.
select pg_temp._assert((select count(*) from public.family_spaces where id = 'b7000000-0000-4000-8000-000000000002') = 1, 'the other family is untouched');
select pg_temp._assert(public.leave_family_as('a7000000-0000-4000-8000-000000000004', 'b7000000-0000-4000-8000-000000000002'), 'the last member leaving deletes the family');

-- Deleting a family directly still works with the trigger in place.
insert into public.family_spaces (id, name) values ('b7000000-0000-4000-8000-000000000003', 'Three');
insert into public.family_memberships (space_id, user_id, role) values ('b7000000-0000-4000-8000-000000000003', 'a7000000-0000-4000-8000-000000000004', 'owner');
delete from public.family_spaces where id = 'b7000000-0000-4000-8000-000000000003';
select pg_temp._assert((select count(*) from public.family_memberships where space_id = 'b7000000-0000-4000-8000-000000000003') = 0, 'a family deleted directly');
-- A family that was already empty is only counted.
insert into public.family_spaces (name) values ('Empty');
select pg_temp._assert(public.empty_family_count() >= 1, 'empty families are counted');

select extensions.ok(true, 'safety and leaving: all checks passed');
select * from extensions.finish();
rollback;
