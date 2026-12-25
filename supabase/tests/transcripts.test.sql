-- Tests for migration 0016_transcripts.sql (spec 10): nothing is queued or
-- readable without consent, "only me" stays out, and words are read exactly by
-- those who can hear the story.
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
    raise exception 'TRANSCRIPTS TEST FAILED: %', p_msg;
  end if;
end $$;
grant execute on function pg_temp._assert(boolean, text) to authenticated, anon, service_role;

-- Runs [p_sql] and fails unless it is refused.
create or replace function pg_temp._refused(p_sql text, p_msg text)
returns void language plpgsql as $$
begin
  begin
    execute p_sql;
  exception when insufficient_privilege or check_violation or raise_exception then
    return;
  end;
  raise exception 'TRANSCRIPTS TEST FAILED: %', p_msg;
end $$;
grant execute on function pg_temp._refused(text, text) to authenticated, anon, service_role;

create or replace function pg_temp._as(p_user text) returns void language sql as $$
  select set_config('request.jwt.claims',
    '{"sub":"' || p_user || '"}', true);
$$;
grant execute on function pg_temp._as(text) to authenticated, anon, service_role;

-- a1 owner, a2 member (creator of most), a3 removed later, a4 outsider.
insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at) values
  ('a1111111-1111-1111-1111-111111111111', 'authenticated', 'authenticated', 't1@test.local', '', now(), now(), now()),
  ('a2222222-2222-2222-2222-222222222222', 'authenticated', 'authenticated', 't2@test.local', '', now(), now(), now()),
  ('a3333333-3333-3333-3333-333333333333', 'authenticated', 'authenticated', 't3@test.local', '', now(), now(), now()),
  ('a4444444-4444-4444-4444-444444444444', 'authenticated', 'authenticated', 't4@test.local', '', now(), now(), now());

create temp table _ids (key text primary key, id uuid);
grant all on _ids to authenticated, anon, service_role;
create temp table _claim (story_id uuid, audio_path text, seconds int, claim_token uuid);
grant all on _claim to service_role;

set local role authenticated;
select pg_temp._as('a1111111-1111-1111-1111-111111111111');
insert into _ids values ('space', public.create_family_space('Words Family'));
reset role;
insert into public.family_memberships (space_id, user_id, role)
select id, u::uuid, 'member' from _ids,
  unnest(array['a2222222-2222-2222-2222-222222222222','a3333333-3333-3333-3333-333333333333']) u
where key = 'space';

-- story ids: f=family, p=private, s=selected(a3), old=before consent
insert into _ids values
  ('f',   'f0000000-0000-0000-0000-00000000000f'),
  ('p',   'f0000000-0000-0000-0000-00000000000a'),
  ('s',   'f0000000-0000-0000-0000-00000000000b'),
  ('old', 'f0000000-0000-0000-0000-00000000000c'),
  ('evil','f0000000-0000-0000-0000-00000000000d'),
  ('n',   'f0000000-0000-0000-0000-00000000000e');

create or replace function pg_temp._story(p_key text, p_visibility text,
  p_path text default null, p_created timestamptz default now(), p_bytes int default 1000)
returns void language plpgsql as $$
declare v_id uuid; v_space uuid; v_path text;
begin
  select id into v_id from _ids where key = p_key;
  select id into v_space from _ids where key = 'space';
  v_path := coalesce(p_path, v_space || '/a2222222-2222-2222-2222-222222222222/' || v_id || '/a.m4a');
  insert into storage.objects (bucket_id, name, metadata)
  values ('story-audio', v_path, jsonb_build_object('size', p_bytes));
  insert into public.stories (id, space_id, title, visibility, audio_path, duration_seconds, created_by, created_at)
  values (v_id, v_space, 'T ' || p_key, p_visibility, v_path, 60, 'a2222222-2222-2222-2222-222222222222', p_created);
end $$;

select pg_temp._story('old', 'family', null, now() - interval '1 day');

-- ---------- consent can't be written around the RPC ----------
set local role authenticated;
select pg_temp._as('a1111111-1111-1111-1111-111111111111');
select pg_temp._assert(
  (public.transcription_settings((select id from _ids where key='space')) ->> 'available')::boolean = false,
  'a fresh project has no transcription service');
select pg_temp._refused(
  $q$select public.set_transcription_enabled((select id from _ids where key='space'), true)$q$,
  'turned on with no service configured');
select pg_temp._refused(
  $q$update public.family_spaces set transcription_enabled = true where id = (select id from _ids where key='space')$q$,
  'owner wrote the consent column directly');
select pg_temp._refused(
  $q$update public.family_spaces set transcription_provider = 'x' where id = (select id from _ids where key='space')$q$,
  'owner wrote the provider directly');
select pg_temp._refused(
  $q$insert into public.family_spaces (name, created_by, transcription_enabled) values ('x', 'a1111111-1111-1111-1111-111111111111', true)$q$,
  'a space was born consenting');
update public.family_spaces set name = 'Words Family 2' where id = (select id from _ids where key='space');
select pg_temp._refused($q$select * from public.transcription_service$q$, 'service row readable by clients');
select pg_temp._refused($q$update public.transcription_service set available = true$q$, 'service row writable by clients');
select pg_temp._refused($q$select * from public.transcription_usage$q$, 'usage readable by clients');
select pg_temp._refused($q$select * from public.claim_transcript('fake', 100)$q$, 'a client claimed');
select pg_temp._refused($q$select public.queue_transcripts('fake')$q$, 'a client queued');
select pg_temp._refused(
  $q$select public.finish_transcript(gen_random_uuid(), gen_random_uuid(), 'fake', 'ar', '[]')$q$,
  'a client saved words');

reset role;
update public.transcription_service set available = true, provider = 'fake', provider_name = 'Fake Words Co';

-- Only the owner turns it on.
set local role authenticated;
select pg_temp._as('a2222222-2222-2222-2222-222222222222');
select pg_temp._refused(
  $q$select public.set_transcription_enabled((select id from _ids where key='space'), true)$q$,
  'a member turned it on');
select pg_temp._as('a4444444-4444-4444-4444-444444444444');
select pg_temp._refused(
  $q$select public.set_transcription_enabled((select id from _ids where key='space'), false)$q$,
  'an outsider turned it off');
select pg_temp._assert(public.transcription_settings((select id from _ids where key='space')) is null,
  'an outsider read the settings');

-- Before consent nothing is queued, whatever is claimed.
reset role; set local role service_role;
select pg_temp._assert(public.queue_transcripts('fake') = 0, 'queued without consent');

reset role; set local role authenticated;
select pg_temp._as('a1111111-1111-1111-1111-111111111111');
select public.set_transcription_enabled((select id from _ids where key='space'), true);
reset role;
select pg_temp._assert(
  (select transcription_changed_by = 'a1111111-1111-1111-1111-111111111111'
      and transcription_provider = 'fake' and transcription_changed_at is not null
   from public.family_spaces where id = (select id from _ids where key='space')),
  'who consented, when and to what is recorded');

select pg_temp._story('f', 'family');
select pg_temp._story('p', 'private');
select pg_temp._story('s', 'selected');
insert into public.story_recipients (story_id, grantee_user_id, granted_by)
values ((select id from _ids where key='s'), 'a3333333-3333-3333-3333-333333333333', 'a2222222-2222-2222-2222-222222222222'),
  ((select id from _ids where key='s'), 'a1111111-1111-1111-1111-111111111111', 'a2222222-2222-2222-2222-222222222222');
-- audio_path pointing at another story's file
select pg_temp._story('evil', 'family',
  (select audio_path || '2' from public.stories where id = (select id from _ids where key='p')));

set local role service_role;
select pg_temp._assert(public.queue_transcripts('other') = 0, 'queued for a service nobody agreed to');
select pg_temp._assert(public.queue_transcripts('fake') = 2,
  'exactly the shared stories saved after consent are queued');
select pg_temp._assert(public.queue_transcripts('fake') = 0, 'queueing twice adds nothing');
reset role;
select pg_temp._assert(
  (select array_agg(s.title order by s.title) = array['T f','T s']
   from public.story_transcripts t join public.stories s on s.id = t.story_id),
  'private, old and foreign-file stories stay out');

-- ---------- the creator asks for one ----------
set local role authenticated;
select pg_temp._as('a1111111-1111-1111-1111-111111111111');
select pg_temp._assert(not public.request_transcript((select id from _ids where key='p')),
  'the family owner asked for someone''s private story');
select pg_temp._as('a3333333-3333-3333-3333-333333333333');
select pg_temp._assert(not public.request_transcript((select id from _ids where key='s')),
  'a listener asked');
select pg_temp._as('a2222222-2222-2222-2222-222222222222');
select pg_temp._assert(not public.request_transcript((select id from _ids where key='evil')),
  'asked for another story''s file');
select pg_temp._assert(public.request_transcript((select id from _ids where key='p')),
  'the creator may ask for their private story');

-- ---------- budget and claim ----------
-- Everything in one transaction shares now(): say which waited longest.
reset role;
update public.story_transcripts set next_try_at = now() - case story_id
  when (select id from _ids where key='f') then interval '3 minutes'
  when (select id from _ids where key='s') then interval '2 minutes'
  else interval '1 minute' end;
set local role service_role;
select pg_temp._assert((select count(*) from public.claim_transcript('fake', 0)) = 0, 'no budget, nothing runs');
select pg_temp._assert((select count(*) from public.claim_transcript('fake', null)) = 0, 'missing budget, nothing runs');
select pg_temp._assert((select count(*) from public.claim_transcript('other', 100)) = 0, 'claimed for another service');
-- 1 minute cap: one 60 s story fits, the next does not.
insert into _claim select * from public.claim_transcript('fake', 1);
select pg_temp._assert((select count(*) from _claim) = 1 and (select seconds from _claim) = 60, 'claims one story');
select pg_temp._assert((select count(*) from public.claim_transcript('fake', 1)) = 0, 'over budget still claimed');
reset role;
select pg_temp._assert((select sum(seconds) from public.transcription_usage) = 60, 'the minutes are booked');
select pg_temp._assert(
  (select count(*) from public.story_transcripts where status = 'queued') = 2, 'the rest wait');

-- finish: the words are stored and the extra length booked
set local role service_role;
select pg_temp._assert(public.finish_transcript(story_id, claim_token, 'fake', 'ar',
  '[{"startMs":0,"endMs":4000,"text":"كنا في شبرا، عند محطة القطار"},{"startMs":4000,"endMs":61000,"text":"Sitto made أُمّ علي"}]'),
  'finish refused') from _claim;
reset role;
select pg_temp._assert(
  (select status = 'ready' and claim_token is null from public.story_transcripts where story_id = (select story_id from _claim)),
  'ready');
select pg_temp._assert((select sum(seconds) from public.transcription_usage) = 61, 'longer audio is booked');
create temp table _ready as select story_id as id from _claim;
grant select on _ready to authenticated, anon;

-- bad segments are refused
select pg_temp._refused($q$update public.story_transcripts set segments = '{"a":1}'$q$, 'object accepted');
select pg_temp._refused($q$update public.story_transcripts set segments = '[{"startMs":5,"endMs":1,"text":"x"}]'$q$, 'bad order accepted');
select pg_temp._refused($q$update public.story_transcripts set segments = '[{"startMs":0,"endMs":1,"text":""}]'$q$, 'empty text accepted');
select pg_temp._refused($q$update public.story_transcripts set segments = '[{"startMs":"0","endMs":1,"text":"x"}]'$q$, 'string time accepted');
select pg_temp._refused($q$update public.story_transcripts set segments = '[{"startMs":0,"text":"x"}]'$q$, 'missing end accepted');
select pg_temp._refused($q$update public.story_transcripts set error_kind = 'Provider said: secret'$q$, 'free error text accepted');

-- Make the ready one the family story 'f' for the access checks below.
select pg_temp._assert(
  (select id from _ready) = (select id from _ids where key='f'), 'the oldest queued story went first');

-- ---------- who reads ----------
set local role authenticated;
select pg_temp._as('a3333333-3333-3333-3333-333333333333');
select pg_temp._assert((select count(*) from public.story_transcripts where story_id = (select id from _ids where key='f')) = 1,
  'a listener reads the words');
select pg_temp._assert((select count(*) from public.story_transcripts where story_id = (select id from _ids where key='p')) = 0,
  'a private story''s row leaked');
select pg_temp._assert(
  public.story_words((select id from _ids where key='f')) ->> 'status' = 'ready'
  and public.story_words((select id from _ids where key='f')) ->> 'is_creator' = 'false',
  'story_words for a listener');
select pg_temp._assert(public.story_words((select id from _ids where key='p')) is null, 'private words returned');
select pg_temp._refused($q$update public.story_transcripts set language = 'en'$q$, 'a client updated');
select pg_temp._refused($q$delete from public.story_transcripts$q$, 'a client deleted');
select pg_temp._refused($q$insert into public.story_transcripts (story_id) values ((select id from _ids where key='old'))$q$,
  'a client inserted');

-- search: Arabic folding, punctuation, no operators, nothing leaks
select pg_temp._assert(
  (select count(*) from public.search_transcripts('شبرا', (select id from _ids where key='space'))) = 1,
  'Arabic word found');
select pg_temp._assert(
  (select start_ms from public.search_transcripts('ام علي', (select id from _ids where key='space'))) = 4000,
  'folded Arabic finds the line and its time');
select pg_temp._assert(
  (select snippet from public.search_transcripts('SITTO', (select id from _ids where key='space'))) like 'Sitto%',
  'case folded');
select pg_temp._assert(
  (select count(*) from public.search_transcripts('شبرا | zzz', (select id from _ids where key='space'))) = 0,
  'operators are words, not operators');
select pg_temp._assert(
  (select count(*) from public.search_transcripts($s$'); drop table stories; -- :* & ! <->$s$, (select id from _ids where key='space'))) = 0,
  'hostile query');
select pg_temp._assert(
  (select count(*) from public.search_transcripts(repeat('شبرا ', 5000), (select id from _ids where key='space'), 100000)) <= 1,
  'long query is cut');
select pg_temp._assert(
  (select count(*) from public.search_transcripts('', (select id from _ids where key='space'))) = 0, 'empty query');
select pg_temp._as('a4444444-4444-4444-4444-444444444444');
select pg_temp._assert(
  (select count(*) from public.search_transcripts('شبرا', (select id from _ids where key='space'))) = 0,
  'search leaked to an outsider');
select pg_temp._assert((select count(*) from public.story_transcripts) = 0, 'outsider read rows');
reset role; set local role anon;
select set_config('request.jwt.claims', '{}', true);
select pg_temp._refused($q$select * from public.story_transcripts$q$, 'anon read words');
select pg_temp._refused($q$select public.story_words(gen_random_uuid())$q$, 'anon rpc');
select pg_temp._refused($q$select * from public.search_transcripts('x', gen_random_uuid())$q$, 'anon search');

-- a removed member loses the words
reset role; set local role authenticated;
select pg_temp._as('a1111111-1111-1111-1111-111111111111');
select public.remove_family_member(id) from public.family_memberships where user_id = 'a3333333-3333-3333-3333-333333333333';
select pg_temp._as('a3333333-3333-3333-3333-333333333333');
select pg_temp._assert((select count(*) from public.story_transcripts) = 0, 'removed member read rows');
select pg_temp._assert(public.story_words((select id from _ids where key='f')) is null, 'removed member rpc');
select pg_temp._assert(
  (select count(*) from public.search_transcripts('شبرا', (select id from _ids where key='space'))) = 0,
  'removed member search');

-- ---------- rechecks while the provider works ----------
reset role; set local role service_role;
delete from _claim;
insert into _claim select * from public.claim_transcript('fake', 1000);
reset role;
-- 's' was next; its recorder opts out while the provider works
select pg_temp._assert((select story_id from _claim) = (select id from _ids where key='s'), 'next claim');
set local role authenticated;
select pg_temp._as('a1111111-1111-1111-1111-111111111111');
update public.stories set transcription_opt_out = true where id = (select id from _ids where key='s');
reset role;
select pg_temp._assert(
  (select not transcription_opt_out from public.stories where id = (select id from _ids where key='s')),
  'someone else opted a story out');
set local role authenticated;
select pg_temp._as('a2222222-2222-2222-2222-222222222222');
update public.stories set transcription_opt_out = true where id = (select id from _ids where key='s');
reset role; set local role service_role;
select pg_temp._assert(not public.transcript_still_wanted(story_id, claim_token, 'fake'), 'opted out still wanted') from _claim;
select pg_temp._assert(not public.finish_transcript(story_id, claim_token, 'fake', 'en', '[{"startMs":0,"endMs":1,"text":"x"}]'),
  'saved after opt out') from _claim;
reset role;
select pg_temp._assert(
  not exists (select 1 from public.story_transcripts where story_id = (select id from _ids where key='s')),
  'the opted out row is gone');

-- private story: asked for, then retries and failure
reset role;
set local role service_role;
delete from _claim;
insert into _claim select * from public.claim_transcript('fake', 1000);
select public.fail_transcript(story_id, claim_token, 'provider_error') from _claim;
reset role;
select pg_temp._assert(
  (select status = 'queued' and attempts = 1 and next_try_at > now() and error_kind = 'provider_error'
   from public.story_transcripts where story_id = (select story_id from _claim)), 'backs off');
set local role service_role;
select pg_temp._assert((select count(*) from public.claim_transcript('fake', 1000)) = 0, 'claimed before its time');
reset role;
update public.story_transcripts set next_try_at = now(), attempts = 3 where story_id = (select story_id from _claim);
set local role service_role;
delete from _claim;
insert into _claim select * from public.claim_transcript('fake', 1000);
select public.fail_transcript(story_id, claim_token, 'timeout') from _claim;
reset role;
select pg_temp._assert(
  (select status = 'failed' from public.story_transcripts where story_id = (select story_id from _claim)), 'gives up');
set local role authenticated;
select pg_temp._as('a2222222-2222-2222-2222-222222222222');
select pg_temp._assert(public.request_transcript((select id from _ids where key='p')), 'try again');
reset role;
select pg_temp._assert(
  (select status = 'queued' and attempts = 0 from public.story_transcripts where story_id = (select id from _ids where key='p')),
  'try again resets');

-- a died run is taken again, and the old token no longer works
set local role service_role;
delete from _claim;
insert into _claim select * from public.claim_transcript('fake', 1000);
reset role;
update public.story_transcripts set claimed_at = now() - interval '31 minutes' where status = 'processing';
create temp table _stale as select * from _claim;
grant select on _stale to service_role;
set local role service_role;
delete from _claim;
insert into _claim select * from public.claim_transcript('fake', 1000);
select pg_temp._assert((select count(*) from _claim) = 1, 'stale run not taken again');
select pg_temp._assert(not public.transcript_still_wanted(story_id, claim_token, 'fake'), 'old token works') from _stale;

-- a story that lost its audience while waiting is not claimed
reset role;
delete from public.story_transcripts where status <> 'ready';
select pg_temp._story('n', 'family');
set local role service_role;
select public.queue_transcripts('fake');
reset role;
update public.stories set visibility = 'private' where id = (select id from _ids where key='n');
set local role service_role;
select pg_temp._assert((select count(*) from public.claim_transcript('fake', 1000)) = 0, 'claimed a story made private');

-- ---------- switch off, new audio, delete all, delete story ----------
reset role;
update public.stories set visibility = 'family' where id = (select id from _ids where key='n');
set local role service_role;
select public.queue_transcripts('fake');
reset role; set local role authenticated;
select pg_temp._as('a1111111-1111-1111-1111-111111111111');
select public.set_transcription_enabled((select id from _ids where key='space'), false);
reset role;
select pg_temp._assert(
  (select count(*) from public.story_transcripts) = 1
  and (select status from public.story_transcripts) = 'ready',
  'off drops what waits and keeps the words');
set local role service_role;
select pg_temp._assert(public.queue_transcripts('fake') = 0, 'queued while off');

reset role;
create temp table _before as select updated_at from public.stories where id = (select id from _ids where key='f');
update public.stories set audio_path = audio_path || 'x' where id = (select id from _ids where key='f');
select pg_temp._assert((select count(*) from public.story_transcripts) = 0, 'new audio kept old words');
select pg_temp._assert(
  (select s.updated_at > b.updated_at from public.stories s, _before b where s.id = (select id from _ids where key='f')),
  'phones are told');

insert into public.story_transcripts (story_id, status, segments) values
  ((select id from _ids where key='f'), 'ready', '[{"startMs":0,"endMs":1,"text":"a"}]'),
  ((select id from _ids where key='n'), 'ready', '[{"startMs":0,"endMs":1,"text":"b"}]');
set local role authenticated;
select pg_temp._as('a2222222-2222-2222-2222-222222222222');
select pg_temp._refused(
  $q$select public.delete_family_transcripts((select id from _ids where key='space'))$q$,
  'a member deleted all');
delete from public.stories where id = (select id from _ids where key='n');
reset role;
select pg_temp._assert((select count(*) from public.story_transcripts) = 1, 'deleting a story deletes its words');
set local role authenticated;
select pg_temp._as('a1111111-1111-1111-1111-111111111111');
select pg_temp._assert(public.delete_family_transcripts((select id from _ids where key='space')) = 1, 'delete all');

-- ---------- the folding matches the app (story_search_test.dart) ----------
reset role;
select pg_temp._assert(public.normalize_for_search('  Om   ALI ') = 'om ali', 'spaces and case');
select pg_temp._assert(public.normalize_for_search('أُمّ عَلِيّ') = public.normalize_for_search('ام علي'), 'tashkeel');
select pg_temp._assert(public.normalize_for_search('إسراء آمال') = 'اسراء امال', 'alefs');
select pg_temp._assert(public.normalize_for_search('على مدرسة') = 'علي مدرسه', 'alef maqsura and ta marbuta');
select pg_temp._assert(public.normalize_for_search('مـــصر') = 'مصر', 'tatweel');
select pg_temp._assert(public.normalize_for_search(U&'\200Fom\200B') = 'om', 'invisible marks');
select pg_temp._assert(public.normalize_for_search(U&'\200B \064B') = '', 'nothing left');

select extensions.ok(true, 'transcripts suite: all assertion groups passed');
select extensions.finish();
rollback;
