-- Spec 10: the words of a story. Inert until the owner does two things after
-- adding a provider adapter to the Edge Function: says so in
-- transcription_service, and a family owner turns transcription on. Nothing
-- here calls anything outside the database, and no trigger can make saving a
-- story fail. Additive only: app versions in the stores keep working.
--
-- Who is included (the consent boundary):
--  * the family's switch is on, and was turned on for the provider that is
--    configured now;
--  * the story is not opted out, and its recorder is still in the family;
--  * it was saved after the switch went on and somebody else may hear it,
--    or its recorder asked for this one story. "Only me" is never queued
--    without that.

-- ---------- which service, if any (server-only, one row, off) ----------
create table public.transcription_service (
  id            boolean primary key default true check (id),
  available     boolean not null default false,
  -- The adapter's id in the Edge Function (TRANSCRIPTION_PROVIDER).
  provider      text not null default '' check (provider ~ '^[a-z0-9_-]{0,40}$'),
  -- The name the family owner reads before agreeing.
  provider_name text not null default '' check (char_length(provider_name) <= 80),
  check (not available or (provider <> '' and provider_name <> ''))
);
insert into public.transcription_service default values;

-- Minutes used per month (UTC), for the budget cap.
create table public.transcription_usage (
  month   date primary key,
  seconds bigint not null default 0 check (seconds >= 0)
);

alter table public.transcription_service enable row level security;
alter table public.transcription_usage enable row level security;
revoke all on public.transcription_service, public.transcription_usage
  from public, anon, authenticated;

-- ---------- the family's switch ----------
alter table public.family_spaces
  add column if not exists transcription_enabled boolean not null default false,
  add column if not exists transcription_enabled_at timestamptz,
  add column if not exists transcription_provider text,
  add column if not exists transcription_changed_by uuid
    references public.profiles (id) on delete set null,
  add column if not exists transcription_changed_at timestamptz;

-- The owner may already update their family's row; these columns are the
-- record of consent, so only set_transcription_enabled writes them. A client
-- runs as anon or authenticated; a security definer function does not.
create or replace function public.guard_transcription_consent()
returns trigger
language plpgsql security invoker
set search_path = ''
as $$
begin
  if current_user in ('anon', 'authenticated') then
    if tg_op = 'INSERT' then
      if new.transcription_enabled
         or new.transcription_enabled_at is not null
         or new.transcription_provider is not null
         or new.transcription_changed_by is not null
         or new.transcription_changed_at is not null then
        raise exception 'transcription_rpc_only' using errcode = '42501';
      end if;
    elsif (new.transcription_enabled, new.transcription_enabled_at,
           new.transcription_provider, new.transcription_changed_by,
           new.transcription_changed_at)
          is distinct from
          (old.transcription_enabled, old.transcription_enabled_at,
           old.transcription_provider, old.transcription_changed_by,
           old.transcription_changed_at) then
      raise exception 'transcription_rpc_only' using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;
revoke execute on function public.guard_transcription_consent()
  from public, anon, authenticated;
drop trigger if exists family_spaces_transcription_guard on public.family_spaces;
create trigger family_spaces_transcription_guard
  before insert or update on public.family_spaces
  for each row execute function public.guard_transcription_consent();

-- ---------- the recorder's opt out ----------
-- The stories_update policy already limits this to the story's creator.
alter table public.stories
  add column if not exists transcription_opt_out boolean not null default false;

-- ---------- text helpers ----------
-- The same folding as normalizeForSearch in the app
-- (lib/features/stories/data/story_search.dart); tested on the same examples.
create or replace function public.normalize_for_search(p_input text)
returns text
language sql immutable parallel safe
set search_path = ''
as $$
  select btrim(regexp_replace(
    lower(translate(
      regexp_replace(
        coalesce(p_input, ''),
        '[\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF\u064B-\u065F\u0670\u0640]',
        '', 'g'),
      U&'\0623\0625\0622\0649\0629', U&'\0627\0627\0627\064A\0647')),
    '\s+', ' ', 'g'));
$$;

-- What is indexed: Arabic punctuation is not part of a word.
create or replace function public.transcript_words(p_input text)
returns text
language sql immutable parallel safe
set search_path = ''
as $$
  select regexp_replace(
    public.normalize_for_search(p_input),
    '[\u060C\u061B\u061F\u06D4\u00AB\u00BB\u2026]', ' ', 'g');
$$;

-- [{startMs, endMs, text}], bounded.
create or replace function public.valid_transcript_segments(p_segments jsonb)
returns boolean
language plpgsql immutable
set search_path = ''
as $$
declare
  s jsonb;
begin
  if jsonb_typeof(p_segments) <> 'array'
     or jsonb_array_length(p_segments) > 5000
     or octet_length(p_segments::text) > 1000000 then
    return false;
  end if;
  for s in select value from jsonb_array_elements(p_segments) loop
    if jsonb_typeof(s) <> 'object'
       or coalesce(jsonb_typeof(s -> 'startMs'), '') <> 'number'
       or coalesce(jsonb_typeof(s -> 'endMs'), '') <> 'number'
       or coalesce(jsonb_typeof(s -> 'text'), '') <> 'string' then
      return false;
    end if;
    if (s ->> 'startMs') !~ '^[0-9]{1,9}$' or (s ->> 'endMs') !~ '^[0-9]{1,9}$'
       or (s ->> 'endMs')::int < (s ->> 'startMs')::int
       or char_length(s ->> 'text') not between 1 and 1000 then
      return false;
    end if;
  end loop;
  return true;
end;
$$;

create or replace function public.transcript_search_text(p_segments jsonb)
returns text
language sql immutable parallel safe
set search_path = ''
as $$
  select public.transcript_words(coalesce(
    (select string_agg(value ->> 'text', ' ')
     from jsonb_array_elements(
       case when jsonb_typeof(p_segments) = 'array' then p_segments
            else '[]'::jsonb end)),
    ''));
$$;

-- ---------- the words ----------
create table public.story_transcripts (
  story_id    uuid primary key references public.stories (id) on delete cascade,
  language    text check (language ~ '^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})?$'),
  status      text not null default 'queued'
              check (status in ('queued', 'processing', 'ready', 'failed')),
  segments    jsonb check (segments is null
                           or public.valid_transcript_segments(segments)),
  translation jsonb check (translation is null
                           or public.valid_transcript_segments(translation)),
  attempts    int not null default 0 check (attempts >= 0),
  -- A short code, never a provider's message.
  error_kind  text check (error_kind ~ '^[a-z_]{1,30}$'),
  requested_by_creator boolean not null default false,
  claim_token   uuid,
  claimed_at    timestamptz,
  next_try_at   timestamptz not null default now(),
  billed_seconds int not null default 0,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  search      tsvector generated always as
              (to_tsvector('simple'::regconfig,
                           public.transcript_search_text(segments))) stored
);
create index story_transcripts_search_idx
  on public.story_transcripts using gin (search);
create index story_transcripts_queue_idx
  on public.story_transcripts (next_try_at)
  where status in ('queued', 'processing');

alter table public.story_transcripts enable row level security;
-- Read exactly when the story can be heard. No write policy and no write
-- grant: only the server (service role) writes.
create policy story_transcripts_select on public.story_transcripts
  for select using (public.can_access_story(story_id));
revoke insert, update, delete, truncate on public.story_transcripts
  from public, anon, authenticated;
revoke select on public.story_transcripts from anon;

drop trigger if exists story_transcripts_touch on public.story_transcripts;
create trigger story_transcripts_touch before update on public.story_transcripts
  for each row execute function public.touch_updated_at();

-- Words that are taken away count as a change of the story, so phones drop
-- their copy at the next sync.
create or replace function public.touch_story_of_removed_transcript()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  update public.stories set updated_at = clock_timestamp()
  where id = old.story_id;
  return null;
end;
$$;
revoke execute on function public.touch_story_of_removed_transcript()
  from public, anon, authenticated;
create trigger story_transcripts_removed after delete on public.story_transcripts
  for each row when (old.status = 'ready')
  execute function public.touch_story_of_removed_transcript();

-- Opting out deletes the words; a new recording makes the old words wrong.
create or replace function public.drop_transcript_of_story()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  delete from public.story_transcripts where story_id = new.id;
  return null;
end;
$$;
revoke execute on function public.drop_transcript_of_story()
  from public, anon, authenticated;
create trigger stories_transcript_opt_out
  after update of transcription_opt_out on public.stories
  for each row when (new.transcription_opt_out)
  execute function public.drop_transcript_of_story();
create trigger stories_transcript_new_audio
  after update of audio_path on public.stories
  for each row when (old.audio_path is distinct from new.audio_path)
  execute function public.drop_transcript_of_story();

-- ---------- who is included ----------
-- The audio must be this story's own file: audio_path is written by a phone,
-- and the server downloads it with a key that can read every family's files.
create or replace function public.transcript_audio_is_own(
  p_path text, p_space uuid, p_creator uuid, p_story uuid)
returns boolean
language sql immutable parallel safe
set search_path = ''
as $$
  select p_path ~ ('^' || p_space || '/' || p_creator || '/' || p_story
                   || '/[A-Za-z0-9_-]+(\.[A-Za-z0-9]+)?$');
$$;

create or replace function public.transcript_eligible(
  p_story uuid, p_provider text, p_requested boolean)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.stories s
    join public.family_spaces f on f.id = s.space_id
    join public.transcription_service v
      on v.available and v.provider = p_provider
    where s.id = p_story
      and f.transcription_enabled
      and f.transcription_provider = p_provider
      and not s.transcription_opt_out
      and public.transcript_audio_is_own(
            s.audio_path, s.space_id, s.created_by, s.id)
      and exists (select 1 from public.family_memberships m
                  where m.space_id = s.space_id and m.user_id = s.created_by)
      and (
        p_requested
        or (s.created_at >= f.transcription_enabled_at
            and (s.visibility = 'family'
                 or (s.visibility = 'selected' and exists (
                       select 1 from public.story_recipients r
                       where r.story_id = s.id))))
      )
  );
$$;

-- What a story costs against the budget. The length is written by a phone,
-- so the file's size is a floor under it (8000 bytes a second is above the
-- 48 kbps the app records at).
create or replace function public.transcript_billable_seconds(p_story uuid)
returns int
language sql stable security definer
set search_path = ''
as $$
  select greatest(
    s.duration_seconds,
    ceil(coalesce((o.metadata ->> 'size')::bigint, 0) / 8000.0)::int,
    1)
  from public.stories s
  join storage.objects o
    on o.bucket_id = 'story-audio' and o.name = s.audio_path
  where s.id = p_story;
$$;

-- ---------- the queue (server only) ----------
-- Adds the eligible stories that have no row yet, and forgets waiting rows
-- that stopped being eligible.
create or replace function public.queue_transcripts(
  p_provider text, p_limit int default 100)
returns int
language plpgsql security definer
set search_path = ''
as $$
declare
  v_added int;
begin
  delete from public.story_transcripts t
  where t.status = 'queued'
    and not public.transcript_eligible(
          t.story_id, p_provider, t.requested_by_creator);
  insert into public.story_transcripts (story_id)
  select s.id
  from public.stories s
  join public.family_spaces f on f.id = s.space_id
  where f.transcription_enabled
    and f.transcription_provider = p_provider
    and s.created_at >= f.transcription_enabled_at
    and s.visibility <> 'private'
    and not exists (
      select 1 from public.story_transcripts t where t.story_id = s.id)
    and public.transcript_eligible(s.id, p_provider, false)
  order by s.created_at
  limit least(greatest(p_limit, 0), 500)
  on conflict (story_id) do nothing;
  get diagnostics v_added = row_count;
  return v_added;
end;
$$;

-- Takes one story to work on and books its length against this month's cap.
-- Nothing is returned when nothing is due or nothing fits any more; the
-- stories stay queued.
create or replace function public.claim_transcript(
  p_provider text, p_cap_minutes int, p_max_attempts int default 4)
returns table (story_id uuid, audio_path text, seconds int, claim_token uuid)
language plpgsql security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_month date := date_trunc('month', now() at time zone 'utc')::date;
  v_left bigint;
  v_story uuid;
  v_path text;
  v_seconds int;
  v_token uuid := gen_random_uuid();
begin
  if p_cap_minutes is null or p_cap_minutes <= 0 then
    return;
  end if;
  -- A run that died for the last time.
  update public.story_transcripts t
  set status = 'failed', error_kind = 'timeout', claim_token = null
  where t.status = 'processing'
    and t.claimed_at < now() - interval '30 minutes'
    and t.attempts >= p_max_attempts;

  insert into public.transcription_usage (month) values (v_month)
  on conflict (month) do nothing;
  -- The row lock makes the check and the booking one step.
  select p_cap_minutes * 60::bigint - u.seconds into v_left
  from public.transcription_usage u where u.month = v_month for update;

  select t.story_id, s.audio_path, b.seconds
    into v_story, v_path, v_seconds
  from public.story_transcripts t
  join public.stories s on s.id = t.story_id
  cross join lateral (
    select public.transcript_billable_seconds(s.id) as seconds) b
  where ((t.status = 'queued' and t.next_try_at <= now())
         or (t.status = 'processing'
             and t.claimed_at < now() - interval '30 minutes'))
    and t.attempts < p_max_attempts
    and b.seconds <= v_left
    and public.transcript_eligible(s.id, p_provider, t.requested_by_creator)
  order by t.next_try_at, t.created_at
  limit 1
  for update of t skip locked;
  if v_story is null then
    return;
  end if;

  update public.transcription_usage u
  set seconds = u.seconds + v_seconds where u.month = v_month;
  update public.story_transcripts t
  set status = 'processing', attempts = t.attempts + 1, error_kind = null,
      claim_token = v_token, claimed_at = now(), billed_seconds = v_seconds
  where t.story_id = v_story;
  return query select v_story, v_path, v_seconds, v_token;
end;
$$;

-- Asked again right before the audio is read. False also removes the row.
create or replace function public.transcript_still_wanted(
  p_story uuid, p_token uuid, p_provider text)
returns boolean
language plpgsql security definer
set search_path = ''
as $$
declare
  v_requested boolean;
begin
  select t.requested_by_creator into v_requested
  from public.story_transcripts t
  where t.story_id = p_story and t.claim_token = p_token
    and t.status = 'processing'
  for update;
  if v_requested is null then
    return false;
  end if;
  if public.transcript_eligible(p_story, p_provider, v_requested) then
    return true;
  end if;
  delete from public.story_transcripts t where t.story_id = p_story;
  return false;
end;
$$;

-- Saves the words, unless consent was withdrawn (or the recording changed)
-- while the provider was working.
create or replace function public.finish_transcript(
  p_story uuid, p_token uuid, p_provider text,
  p_language text, p_segments jsonb)
returns boolean
language plpgsql security definer
set search_path = ''
as $$
declare
  v_billed int;
  v_heard int;
begin
  if not public.transcript_still_wanted(p_story, p_token, p_provider) then
    return false;
  end if;
  select t.billed_seconds into v_billed
  from public.story_transcripts t where t.story_id = p_story;
  update public.story_transcripts t
  set status = 'ready', language = p_language, segments = p_segments,
      error_kind = null, claim_token = null, claimed_at = null
  where t.story_id = p_story;
  -- The provider heard more than was booked: book the rest.
  select coalesce(ceil(max((value ->> 'endMs')::int) / 1000.0), 0)::int
    into v_heard from jsonb_array_elements(p_segments);
  if v_heard > v_billed then
    update public.transcription_usage u
    set seconds = u.seconds + (v_heard - v_billed)
    where u.month = date_trunc('month', now() at time zone 'utc')::date;
  end if;
  return true;
end;
$$;

-- A try that didn't work: later again, or failed for good.
create or replace function public.fail_transcript(
  p_story uuid, p_token uuid, p_kind text,
  p_permanent boolean default false, p_max_attempts int default 4)
returns void
language sql security definer
set search_path = ''
as $$
  update public.story_transcripts t
  set status = case when p_permanent or t.attempts >= p_max_attempts
                    then 'failed' else 'queued' end,
      error_kind = p_kind,
      next_try_at = now() + (t.attempts * t.attempts * interval '10 minutes'),
      claim_token = null, claimed_at = null
  where t.story_id = p_story and t.claim_token = p_token
    and t.status = 'processing';
$$;

revoke execute on function
  public.transcript_eligible(uuid, text, boolean),
  public.transcript_billable_seconds(uuid),
  public.queue_transcripts(text, int),
  public.claim_transcript(text, int, int),
  public.transcript_still_wanted(uuid, uuid, text),
  public.finish_transcript(uuid, uuid, text, text, jsonb),
  public.fail_transcript(uuid, uuid, text, boolean, int)
  from public, anon, authenticated;
grant execute on function
  public.queue_transcripts(text, int),
  public.claim_transcript(text, int, int),
  public.transcript_still_wanted(uuid, uuid, text),
  public.finish_transcript(uuid, uuid, text, text, jsonb),
  public.fail_transcript(uuid, uuid, text, boolean, int)
  to service_role;

-- ---------- what the app calls ----------
-- What Settings and the story menu need; null for someone outside the
-- family.
create or replace function public.transcription_settings(p_space uuid)
returns jsonb
language sql stable security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'available', v.available,
    'provider_name', case when v.available then v.provider_name else '' end,
    'enabled', f.transcription_enabled
               and (not v.available or f.transcription_provider = v.provider),
    'is_owner', public.is_space_owner(f.id),
    'has_words', public.is_space_owner(f.id) and exists (
      select 1 from public.story_transcripts t
      join public.stories s on s.id = t.story_id
      where s.space_id = f.id))
  from public.family_spaces f
  cross join public.transcription_service v
  where f.id = p_space and public.is_space_member(f.id);
$$;

-- The consent: who, when, and for which service. Turning it on needs a
-- configured service; turning it off always works and stops what waits.
create or replace function public.set_transcription_enabled(
  p_space uuid, p_enabled boolean)
returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  v_provider text;
begin
  if not public.is_space_owner(p_space) then
    raise exception 'not_owner' using errcode = '42501';
  end if;
  if p_enabled then
    select v.provider into v_provider
    from public.transcription_service v where v.available;
    if v_provider is null then
      raise exception 'transcription_unavailable';
    end if;
    update public.family_spaces f
    set transcription_enabled = true,
        -- Kept while it stays on, so turning it on twice hides nothing.
        transcription_enabled_at = case
          when f.transcription_enabled
               and f.transcription_provider = v_provider
          then f.transcription_enabled_at else now() end,
        transcription_provider = v_provider,
        transcription_changed_by = auth.uid(),
        transcription_changed_at = now()
    where f.id = p_space;
  else
    update public.family_spaces f
    set transcription_enabled = false,
        transcription_changed_by = auth.uid(),
        transcription_changed_at = now()
    where f.id = p_space;
    delete from public.story_transcripts t
    using public.stories s
    where s.id = t.story_id and s.space_id = p_space and t.status <> 'ready';
  end if;
  return public.transcription_settings(p_space);
end;
$$;

create or replace function public.delete_family_transcripts(p_space uuid)
returns int
language plpgsql security definer
set search_path = ''
as $$
declare
  v_count int;
begin
  if not public.is_space_owner(p_space) then
    raise exception 'not_owner' using errcode = '42501';
  end if;
  delete from public.story_transcripts t
  using public.stories s
  where s.id = t.story_id and s.space_id = p_space;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- One story's words and what may be done about them; null when the caller
-- may not hear the story.
create or replace function public.story_words(p_story uuid)
returns jsonb
language sql stable security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'family_enabled', coalesce(
      (public.transcription_settings(s.space_id) ->> 'enabled')::boolean, false),
    'is_creator', s.created_by = auth.uid(),
    'opted_out', s.created_by = auth.uid() and s.transcription_opt_out,
    'status', t.status,
    'language', t.language,
    'segments', case when t.status = 'ready' then t.segments end)
  from public.stories s
  left join public.story_transcripts t on t.story_id = s.id
  where s.id = p_story and public.can_access_story(s.id);
$$;

-- The recorder asks for one story (also "Try again"). This is the only way
-- an "only me" or an older story is ever sent.
create or replace function public.request_transcript(p_story uuid)
returns boolean
language plpgsql security definer
set search_path = ''
as $$
declare
  v_provider text;
begin
  select v.provider into v_provider
  from public.transcription_service v where v.available;
  if v_provider is null
     or not exists (select 1 from public.stories s
                    where s.id = p_story and s.created_by = auth.uid()
                      and public.can_access_story(s.id))
     or not public.transcript_eligible(p_story, v_provider, true) then
    return false;
  end if;
  insert into public.story_transcripts as t (story_id, requested_by_creator)
  values (p_story, true)
  on conflict (story_id) do update
    set status = 'queued', attempts = 0, error_kind = null,
        next_try_at = now(), requested_by_creator = true
    where t.status in ('queued', 'failed');
  return true;
end;
$$;

-- Words of stories the caller may hear. The query is plain text: tsquery
-- operators in it mean nothing.
create or replace function public.search_transcripts(
  p_query text, p_space uuid, p_limit int default 20)
returns table (story_id uuid, start_ms int, snippet text)
language sql stable security invoker
set search_path = ''
as $$
  with q as (
    select plainto_tsquery('simple'::regconfig, w) as query,
           tsvector_to_array(to_tsvector('simple'::regconfig, w)) as words
    from (select public.transcript_words(left(p_query, 100)) as w) n
  )
  select t.story_id, m.start_ms, m.snippet
  from q
  join public.story_transcripts t
    on t.status = 'ready' and t.search @@ q.query
  join public.stories s on s.id = t.story_id and s.space_id = p_space
  cross join lateral (
    select (g.value ->> 'startMs')::int as start_ms,
           left(g.value ->> 'text', 160) as snippet
    from jsonb_array_elements(t.segments) with ordinality g
    order by (
      select count(*) from unnest(q.words) w
      where w = any (tsvector_to_array(to_tsvector(
        'simple'::regconfig,
        public.transcript_words(g.value ->> 'text'))))) desc, g.ordinality
    limit 1
  ) m
  where public.can_access_story(t.story_id)
  order by s.created_at desc
  limit least(greatest(coalesce(p_limit, 20), 1), 50);
$$;

revoke execute on function
  public.transcription_settings(uuid),
  public.set_transcription_enabled(uuid, boolean),
  public.delete_family_transcripts(uuid),
  public.story_words(uuid),
  public.request_transcript(uuid),
  public.search_transcripts(text, uuid, int)
  from public, anon;
grant execute on function
  public.transcription_settings(uuid),
  public.set_transcription_enabled(uuid, boolean),
  public.delete_family_transcripts(uuid),
  public.story_words(uuid),
  public.request_transcript(uuid),
  public.search_transcripts(text, uuid, int)
  to authenticated;
