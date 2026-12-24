-- Spec 18, section 2: find files in storage that no story, photo or person
-- uses any more. READ ONLY on purpose: it lists and counts, nothing here
-- deletes. Deleting rows of storage.objects in SQL would leave the files
-- behind (the Storage API must do it), and removing recordings can't be
-- undone, so that step waits for the owner to look at the counts first
-- (docs/features/database-design.md, "Orphan objects").
--
-- Careful by design: an object is listed only when its path is one of ours
-- (0005) and its story, photo or person row is gone. Other paths, and extra
-- files of a story that still exists, are never listed. The default of 7 days
-- (not 24 hours) leaves room for phones that finish a send much later.
create or replace function public.orphan_media(p_grace interval default interval '7 days')
returns table (bucket_id text, name text, bytes bigint, created_at timestamptz)
language sql stable security definer
set search_path = ''
as $$
  select o.bucket_id, o.name,
         coalesce((o.metadata ->> 'size')::bigint, 0), o.created_at
  from storage.objects o
  where o.created_at < now() - greatest(p_grace, interval '24 hours')
    and public.storage_space_id(o.name) is not null
    and public.storage_segment_uuid(o.name, 3) is not null
    and case
      when o.bucket_id = 'story-audio'
        then not exists (
          select 1 from public.stories s
          where s.id = public.storage_segment_uuid(o.name, 3) or s.audio_path = o.name)
      when o.bucket_id = 'family-photos'
           and public.storage_segment_text(o.name, 2) = 'persons'
        then not exists (
          select 1 from public.persons p
          where p.id = public.storage_segment_uuid(o.name, 3) or p.photo_path = o.name)
      when o.bucket_id = 'family-photos'
        then not exists (
          select 1 from public.photos f
          where f.id = public.storage_segment_uuid(o.name, 3) or f.image_path = o.name)
      else false
    end;
$$;

-- The dry run: how many files and bytes per bucket. No names.
create or replace function public.orphan_media_counts(p_grace interval default interval '7 days')
returns table (bucket_id text, files bigint, bytes bigint)
language sql stable security definer
set search_path = ''
as $$
  select o.bucket_id, count(*), sum(o.bytes)::bigint
  from public.orphan_media(p_grace) o
  group by o.bucket_id;
$$;

-- Paths hold family and user ids: only the server may ask.
revoke execute on function public.orphan_media(interval) from public, anon, authenticated;
revoke execute on function public.orphan_media_counts(interval) from public, anon, authenticated;
grant execute on function public.orphan_media(interval) to service_role;
grant execute on function public.orphan_media_counts(interval) to service_role;
