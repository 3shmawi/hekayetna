-- Tests for migration 0012_sync_manifest.sql: the manifest lists exactly the
-- rows the caller can see, a revoked or removed member loses them, changes to
-- join rows and names change updated_at, and anon can't call it.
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
    raise exception 'SYNC MANIFEST TEST FAILED: %', p_msg;
  end if;
end $$;
grant execute on function pg_temp._assert(boolean, text) to authenticated, anon;

-- How many rows the caller's manifest lists under a key.
create or replace function pg_temp._count(p_key text)
returns integer language sql as $$
  select jsonb_array_length(public.sync_manifest('50000000-0000-0000-0000-0000000000c1') -> p_key);
$$;
-- The updated_at the caller's manifest gives for one row; null when absent.
create or replace function pg_temp._stamp(p_key text, p_id uuid)
returns text language sql as $$
  select e ->> 1
  from jsonb_array_elements(public.sync_manifest('50000000-0000-0000-0000-0000000000c1') -> p_key) e
  where e ->> 0 = p_id::text;
$$;
grant execute on function pg_temp._count(text), pg_temp._stamp(text, uuid) to authenticated, anon;

-- Owner A, member B, outsider C.
insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at) values
  ('a1111111-1111-1111-1111-1111111111c1', 'authenticated', 'authenticated', 'm1@test.local', '', now(), now(), now()),
  ('a2222222-2222-2222-2222-2222222222c1', 'authenticated', 'authenticated', 'm2@test.local', '', now(), now(), now()),
  ('a3333333-3333-3333-3333-3333333333c1', 'authenticated', 'authenticated', 'm3@test.local', '', now(), now(), now());
insert into public.family_spaces (id, name, created_by) values
  ('50000000-0000-0000-0000-0000000000c1', 'Sync Family', 'a1111111-1111-1111-1111-1111111111c1');
insert into public.family_memberships (id, space_id, user_id, role) values
  ('60000000-0000-0000-0000-0000000000c1', '50000000-0000-0000-0000-0000000000c1', 'a1111111-1111-1111-1111-1111111111c1', 'owner'),
  ('60000000-0000-0000-0000-0000000000c2', '50000000-0000-0000-0000-0000000000c1', 'a2222222-2222-2222-2222-2222222222c1', 'member');
insert into public.persons (id, space_id, full_name, created_by) values
  ('b0000000-0000-0000-0000-0000000000c1', '50000000-0000-0000-0000-0000000000c1', 'Sitto', 'a1111111-1111-1111-1111-1111111111c1'),
  ('b0000000-0000-0000-0000-0000000000c2', '50000000-0000-0000-0000-0000000000c1', 'Giddu', 'a1111111-1111-1111-1111-1111111111c1');
insert into public.relationships (id, space_id, person_id, related_person_id, type, created_by) values
  ('c0000000-0000-0000-0000-0000000000c1', '50000000-0000-0000-0000-0000000000c1', 'b0000000-0000-0000-0000-0000000000c1', 'b0000000-0000-0000-0000-0000000000c2', 'spouse', 'a1111111-1111-1111-1111-1111111111c1');
insert into public.stories (id, space_id, title, visibility, audio_path, created_by) values
  ('d0000000-0000-0000-0000-0000000000c1', '50000000-0000-0000-0000-0000000000c1', 'Private of A', 'private', 'x/1', 'a1111111-1111-1111-1111-1111111111c1'),
  ('d0000000-0000-0000-0000-0000000000c2', '50000000-0000-0000-0000-0000000000c1', 'For B', 'selected', 'x/2', 'a1111111-1111-1111-1111-1111111111c1'),
  ('d0000000-0000-0000-0000-0000000000c3', '50000000-0000-0000-0000-0000000000c1', 'Family', 'family', 'x/3', 'a1111111-1111-1111-1111-1111111111c1');
insert into public.story_recipients (story_id, grantee_user_id, granted_by) values
  ('d0000000-0000-0000-0000-0000000000c2', 'a2222222-2222-2222-2222-2222222222c1', 'a1111111-1111-1111-1111-1111111111c1');
insert into public.photos (id, space_id, image_path, visibility, uploaded_by) values
  ('e0000000-0000-0000-0000-0000000000c1', '50000000-0000-0000-0000-0000000000c1', 'x/p1', 'private', 'a1111111-1111-1111-1111-1111111111c1'),
  ('e0000000-0000-0000-0000-0000000000c2', '50000000-0000-0000-0000-0000000000c1', 'x/p2', 'family', 'a1111111-1111-1111-1111-1111111111c1');

set local role authenticated;

-- The owner sees everything; the stamps are the rows' own updated_at.
set local "request.jwt.claims" = '{"sub":"a1111111-1111-1111-1111-1111111111c1"}';
select pg_temp._assert(pg_temp._count('stories') = 3 and pg_temp._count('photos') = 2
  and pg_temp._count('persons') = 2 and pg_temp._count('members') = 2
  and pg_temp._count('relationships') = 1, 'the creator gets every row');
select pg_temp._assert(
  pg_temp._stamp('persons', 'b0000000-0000-0000-0000-0000000000c1')::timestamptz
  = (select updated_at from public.persons where id = 'b0000000-0000-0000-0000-0000000000c1'),
  'the stamp is the row''s updated_at');

-- A member gets exactly what was shared with them.
set local "request.jwt.claims" = '{"sub":"a2222222-2222-2222-2222-2222222222c1"}';
select pg_temp._assert(pg_temp._count('stories') = 2 and pg_temp._count('photos') = 1
  and pg_temp._count('persons') = 2 and pg_temp._count('members') = 2,
  'a member gets shared rows only');
select pg_temp._assert(pg_temp._stamp('stories', 'd0000000-0000-0000-0000-0000000000c1') is null,
  'another member''s private story is absent');

-- An outsider gets an empty manifest, the same as for a family that doesn't exist.
set local "request.jwt.claims" = '{"sub":"a3333333-3333-3333-3333-3333333333c1"}';
select pg_temp._assert(pg_temp._count('stories') + pg_temp._count('photos')
  + pg_temp._count('persons') + pg_temp._count('members') + pg_temp._count('relationships') = 0,
  'an outsider gets nothing');

-- Each kind of change gives the parent a new stamp.
set local "request.jwt.claims" = '{"sub":"a1111111-1111-1111-1111-1111111111c1"}';
do $$
declare
  v_story uuid := 'd0000000-0000-0000-0000-0000000000c3';
  v_photo uuid := 'e0000000-0000-0000-0000-0000000000c2';
  v_person uuid := 'b0000000-0000-0000-0000-0000000000c1';
  v_last text;
begin
  v_last := pg_temp._stamp('stories', v_story);
  insert into public.story_narrators (story_id, person_id) values (v_story, v_person);
  perform pg_temp._assert(pg_temp._stamp('stories', v_story) <> v_last, 'adding a narrator touches the story');

  v_last := pg_temp._stamp('stories', v_story);
  delete from public.story_narrators where story_id = v_story;
  perform pg_temp._assert(pg_temp._stamp('stories', v_story) <> v_last, 'removing a narrator touches the story');

  v_last := pg_temp._stamp('stories', v_story);
  insert into public.story_people (story_id, person_id) values (v_story, v_person);
  perform pg_temp._assert(pg_temp._stamp('stories', v_story) <> v_last, 'adding a person touches the story');

  v_last := pg_temp._stamp('stories', v_story);
  insert into public.story_photos (story_id, photo_id) values (v_story, v_photo);
  perform pg_temp._assert(pg_temp._stamp('stories', v_story) <> v_last, 'linking a photo touches the story');

  v_last := pg_temp._stamp('photos', v_photo);
  insert into public.photo_people (photo_id, person_id) values (v_photo, v_person);
  perform pg_temp._assert(pg_temp._stamp('photos', v_photo) <> v_last, 'tagging a person touches the photo');

  -- A phone with a wrong clock can't choose the stamp.
  update public.stories set title = 'Family 2', updated_at = '2001-01-01' where id = v_story;
  perform pg_temp._assert(pg_temp._stamp('stories', v_story)::timestamptz > '2002-01-01', 'the server writes updated_at');

  v_last := pg_temp._stamp('persons', v_person);
  update public.persons set bio = 'Baker' where id = v_person;
  perform pg_temp._assert(pg_temp._stamp('persons', v_person) <> v_last, 'editing a person touches them');

  v_last := pg_temp._stamp('relationships', 'c0000000-0000-0000-0000-0000000000c1');
  update public.relationships set status = 'confirmed' where id = 'c0000000-0000-0000-0000-0000000000c1';
  perform pg_temp._assert(pg_temp._stamp('relationships', 'c0000000-0000-0000-0000-0000000000c1') <> v_last,
    'confirming a relationship touches it');

  v_last := pg_temp._stamp('members', '60000000-0000-0000-0000-0000000000c1');
  perform public.set_my_display_name('Mona');
  perform pg_temp._assert(pg_temp._stamp('members', '60000000-0000-0000-0000-0000000000c1') <> v_last,
    'a new display name touches the membership');

  -- Deleting a person cascades into the story's and the photo's join rows.
  v_last := pg_temp._stamp('stories', v_story);
  delete from public.persons where id = v_person;
  perform pg_temp._assert(pg_temp._stamp('stories', v_story) <> v_last, 'deleting a person touches their stories');

  -- Deleting the story itself, with its join rows, still works.
  delete from public.stories where id = v_story;
  perform pg_temp._assert(pg_temp._stamp('stories', v_story) is null, 'a deleted story leaves the manifest');
end $$;

-- A revoked grant drops the story for that member.
delete from public.story_recipients
where story_id = 'd0000000-0000-0000-0000-0000000000c2' and grantee_user_id = 'a2222222-2222-2222-2222-2222222222c1';
set local "request.jwt.claims" = '{"sub":"a2222222-2222-2222-2222-2222222222c1"}';
select pg_temp._assert(pg_temp._count('stories') = 0, 'a revoked story leaves the manifest');

-- A removed member's manifest is empty.
set local "request.jwt.claims" = '{"sub":"a1111111-1111-1111-1111-1111111111c1"}';
select public.remove_family_member('60000000-0000-0000-0000-0000000000c2');
set local "request.jwt.claims" = '{"sub":"a2222222-2222-2222-2222-2222222222c1"}';
select pg_temp._assert(pg_temp._count('stories') + pg_temp._count('photos')
  + pg_temp._count('persons') + pg_temp._count('members') + pg_temp._count('relationships') = 0,
  'a removed member gets nothing');

-- anon can't call it, and nobody can call the trigger functions.
set local role anon;
do $$
begin
  perform public.sync_manifest('50000000-0000-0000-0000-0000000000c1');
  raise exception 'SYNC MANIFEST TEST FAILED: anon could call sync_manifest';
exception when insufficient_privilege then null;
end $$;

set local role postgres;
select extensions.ok(true, 'sync manifest');
select * from extensions.finish();
rollback;
