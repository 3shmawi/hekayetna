-- Tests for migration 0014_orphan_media.sql: only files whose story, photo or
-- person is gone are listed, never new or unknown ones, nothing is deleted,
-- and app users can't ask.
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
    raise exception 'ORPHAN MEDIA TEST FAILED: %', p_msg;
  end if;
end $$;

insert into auth.users (id, instance_id, aud, role, email, encrypted_password, email_confirmed_at, raw_user_meta_data, raw_app_meta_data, created_at, updated_at)
values ('a1400000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'orphan@example.test', '', now(), '{}', '{}', now(), now());
insert into public.profiles (id) values ('a1400000-0000-0000-0000-000000000001') on conflict do nothing;
insert into public.family_spaces (id, name, created_by)
values ('b1400000-0000-0000-0000-000000000001', 'F', 'a1400000-0000-0000-0000-000000000001');
insert into public.stories (id, space_id, title, audio_path, created_by)
values ('c1400000-0000-0000-0000-000000000001', 'b1400000-0000-0000-0000-000000000001', 'T',
        'b1400000-0000-0000-0000-000000000001/a1400000-0000-0000-0000-000000000001/c1400000-0000-0000-0000-000000000001/a.m4a',
        'a1400000-0000-0000-0000-000000000001');
insert into public.photos (id, space_id, image_path, uploaded_by)
values ('d1400000-0000-0000-0000-000000000001', 'b1400000-0000-0000-0000-000000000001',
        'b1400000-0000-0000-0000-000000000001/a1400000-0000-0000-0000-000000000001/d1400000-0000-0000-0000-000000000001/a.jpg',
        'a1400000-0000-0000-0000-000000000001');
insert into public.persons (id, space_id, full_name, created_by)
values ('e1400000-0000-0000-0000-000000000001', 'b1400000-0000-0000-0000-000000000001', 'P',
        'a1400000-0000-0000-0000-000000000001');

insert into storage.objects (bucket_id, name, created_at, metadata)
select v.bucket, 'b1400000-0000-0000-0000-000000000001/' || v.path, now() - v.age, '{"size": 10}'::jsonb
from (values
  -- In use: never listed, also an extra file of a story that exists.
  ('story-audio', 'a1400000-0000-0000-0000-000000000001/c1400000-0000-0000-0000-000000000001/a.m4a', interval '30 days'),
  ('story-audio', 'a1400000-0000-0000-0000-000000000001/c1400000-0000-0000-0000-000000000001/old.m4a', interval '30 days'),
  ('family-photos', 'a1400000-0000-0000-0000-000000000001/d1400000-0000-0000-0000-000000000001/a.jpg', interval '30 days'),
  ('family-photos', 'persons/e1400000-0000-0000-0000-000000000001/a.jpg', interval '30 days'),
  -- Gone and old: listed.
  ('story-audio', 'a1400000-0000-0000-0000-000000000001/c1400000-0000-0000-0000-000000000099/gone.m4a', interval '30 days'),
  ('family-photos', 'a1400000-0000-0000-0000-000000000001/d1400000-0000-0000-0000-000000000099/gone.jpg', interval '30 days'),
  ('family-photos', 'persons/e1400000-0000-0000-0000-000000000099/gone.jpg', interval '30 days'),
  -- Gone but new (2 days, 1 hour), or not a path of ours: not listed.
  ('story-audio', 'a1400000-0000-0000-0000-000000000001/c1400000-0000-0000-0000-000000000098/two-days.m4a', interval '2 days'),
  ('story-audio', 'a1400000-0000-0000-0000-000000000001/c1400000-0000-0000-0000-000000000097/hour.m4a', interval '1 hour'),
  ('story-audio', 'not-a-uuid/x/odd.m4a', interval '30 days')
) as v(bucket, path, age);

select pg_temp._assert(
  (select array_agg(split_part(name, '/', 4) order by bucket_id, name) from public.orphan_media())
    @> array['gone.m4a', 'gone.jpg']
  and (select count(*) from public.orphan_media()) = 3,
  'exactly the three old files without a row are listed');
select pg_temp._assert(
  (select count(*) from public.orphan_media(interval '1 day')) = 4, 'a shorter grace lists the two-day-old one');
select pg_temp._assert(
  (select count(*) from public.orphan_media(interval '0')) = 4, 'the grace can never go under 24 hours');
select pg_temp._assert(
  (select files = 2 and bytes = 20 from public.orphan_media_counts() where bucket_id = 'family-photos'),
  'counts add up per bucket');
select pg_temp._assert(
  (select count(*) from storage.objects where name like 'b1400000%') = 10, 'nothing was deleted');

select pg_temp._assert(
  not has_function_privilege(r, f, 'execute'), r || ' cannot run ' || f)
from unnest(array['anon', 'authenticated']) r,
     unnest(array['public.orphan_media(interval)', 'public.orphan_media_counts(interval)']) f;
select pg_temp._assert(
  has_function_privilege('service_role', 'public.orphan_media_counts(interval)', 'execute'), 'the server can');

select extensions.ok(true, 'orphan media');
select * from extensions.finish();
rollback;
