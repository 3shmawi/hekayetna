-- Local-first sync (spec 12, ADR 0002): the phone asks which rows it may see
-- and when each one last changed, then fetches only what is different and
-- deletes what is no longer listed.
--  * Every synced table has a server-written updated_at. Phones compare it
--    for equality, never by clock, so a wrong phone clock can't hide a change.
--  * A story's updated_at also changes with its join rows, a photo's with its
--    people, and a member's with their display name.
--  * sync_manifest runs as the caller: row-level security decides every row.
-- Additive only: the app versions already in the stores keep working.

alter table public.relationships
  add column if not exists updated_at timestamptz not null default now();
alter table public.photos
  add column if not exists updated_at timestamptz not null default now();
alter table public.family_memberships
  add column if not exists updated_at timestamptz not null default now();

-- ---------- updated_at is written by the server ----------
create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := clock_timestamp();
  return new;
end;
$$;
revoke execute on function public.touch_updated_at() from public, anon, authenticated;

drop trigger if exists stories_touch on public.stories;
create trigger stories_touch before update on public.stories
  for each row execute function public.touch_updated_at();
drop trigger if exists persons_touch on public.persons;
create trigger persons_touch before update on public.persons
  for each row execute function public.touch_updated_at();
drop trigger if exists relationships_touch on public.relationships;
create trigger relationships_touch before update on public.relationships
  for each row execute function public.touch_updated_at();
drop trigger if exists photos_touch on public.photos;
create trigger photos_touch before update on public.photos
  for each row execute function public.touch_updated_at();
drop trigger if exists memberships_touch on public.family_memberships;
create trigger memberships_touch before update on public.family_memberships
  for each row execute function public.touch_updated_at();

-- ---------- join rows count as a change of their parent ----------
-- security definer: someone may change a join row without being allowed to
-- update the parent (a listener leaving a story, a person being deleted).
-- When the parent itself is being deleted the update finds no row.
create or replace function public.touch_story_of_join_row()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  update public.stories set updated_at = clock_timestamp()
  where id = case when tg_op = 'DELETE' then old.story_id else new.story_id end;
  return null;
end;
$$;
revoke execute on function public.touch_story_of_join_row() from public, anon, authenticated;

create or replace function public.touch_photo_of_join_row()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  update public.photos set updated_at = clock_timestamp()
  where id = case when tg_op = 'DELETE' then old.photo_id else new.photo_id end;
  return null;
end;
$$;
revoke execute on function public.touch_photo_of_join_row() from public, anon, authenticated;

drop trigger if exists story_narrators_touch on public.story_narrators;
create trigger story_narrators_touch after insert or update or delete on public.story_narrators
  for each row execute function public.touch_story_of_join_row();
drop trigger if exists story_people_touch on public.story_people;
create trigger story_people_touch after insert or update or delete on public.story_people
  for each row execute function public.touch_story_of_join_row();
drop trigger if exists story_photos_touch on public.story_photos;
create trigger story_photos_touch after insert or update or delete on public.story_photos
  for each row execute function public.touch_story_of_join_row();
drop trigger if exists story_recipients_touch on public.story_recipients;
create trigger story_recipients_touch after insert or update or delete on public.story_recipients
  for each row execute function public.touch_story_of_join_row();
drop trigger if exists photo_people_touch on public.photo_people;
create trigger photo_people_touch after insert or update or delete on public.photo_people
  for each row execute function public.touch_photo_of_join_row();

-- The member list shows profiles.display_name.
create or replace function public.touch_memberships_of_profile()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  update public.family_memberships set updated_at = clock_timestamp()
  where user_id = new.id;
  return null;
end;
$$;
revoke execute on function public.touch_memberships_of_profile() from public, anon, authenticated;

drop trigger if exists profiles_touch_memberships on public.profiles;
create trigger profiles_touch_memberships after update of display_name on public.profiles
  for each row when (old.display_name is distinct from new.display_name)
  execute function public.touch_memberships_of_profile();

-- ---------- the manifest ----------
create or replace function public.sync_manifest(p_space uuid)
returns jsonb
language sql stable security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'stories', (
      select coalesce(jsonb_agg(jsonb_build_array(t.id, t.updated_at)), '[]'::jsonb)
      from public.stories t where t.space_id = p_space),
    'persons', (
      select coalesce(jsonb_agg(jsonb_build_array(t.id, t.updated_at)), '[]'::jsonb)
      from public.persons t where t.space_id = p_space),
    'relationships', (
      select coalesce(jsonb_agg(jsonb_build_array(t.id, t.updated_at)), '[]'::jsonb)
      from public.relationships t where t.space_id = p_space),
    'members', (
      select coalesce(jsonb_agg(jsonb_build_array(t.id, t.updated_at)), '[]'::jsonb)
      from public.family_memberships t where t.space_id = p_space),
    'photos', (
      select coalesce(jsonb_agg(jsonb_build_array(t.id, t.updated_at)), '[]'::jsonb)
      from public.photos t where t.space_id = p_space)
  );
$$;
revoke execute on function public.sync_manifest(uuid) from public, anon;
grant execute on function public.sync_manifest(uuid) to authenticated;
