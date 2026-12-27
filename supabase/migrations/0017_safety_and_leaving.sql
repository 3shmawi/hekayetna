-- Spec 19: terms acceptance, reports, hiding a member, leaving a family, and
-- no family data left behind once nobody is in the family.
--  * terms_acceptances: which version of the rules a member agreed to. Each
--    member adds and reads only their own rows; nobody edits them.
--  * content_reports: written only through report_content(), which checks that
--    the caller can see what they report. No member can read the table (not
--    even the family owner, who may be the person reported): the app's owner
--    reads it in the dashboard (docs/features/safety.md).
--  * member_blocks: "hide this member from me". One-sided and quiet: the
--    member who hides stops receiving the other's stories and photos; the
--    other member is not told. Undoing it brings back what was shared.
--  * leave_family_as(): server only, called by the leave-family function,
--    which then removes the files (SQL can't delete files in Storage).
--  * When the last member leaves or deletes their account, the family goes
--    with them. Families that were already empty are NOT deleted here: that
--    can't be undone, so the owner looks at empty_family_count() first.
-- Additive for the app: versions already in the stores keep working.

-- ---------- 1. terms ----------
create table public.terms_acceptances (
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  version     int  not null check (version between 1 and 10000),
  accepted_at timestamptz not null default now(),
  primary key (user_id, version)
);
alter table public.terms_acceptances enable row level security;
revoke all on public.terms_acceptances from anon, authenticated;
grant select on public.terms_acceptances to authenticated;
-- accepted_at is always the server's.
grant insert (user_id, version) on public.terms_acceptances to authenticated;
grant all on public.terms_acceptances to service_role;
create policy terms_select_own on public.terms_acceptances
  for select to authenticated using (user_id = (select auth.uid()));
create policy terms_insert_own on public.terms_acceptances
  for insert to authenticated with check (user_id = (select auth.uid()));

-- ---------- 2. hiding a member ----------
create table public.member_blocks (
  user_id         uuid not null default auth.uid() references auth.users (id) on delete cascade,
  blocked_user_id uuid not null references auth.users (id) on delete cascade,
  created_at      timestamptz not null default now(),
  primary key (user_id, blocked_user_id),
  check (user_id <> blocked_user_id)
);
create index member_blocks_blocked_idx on public.member_blocks (blocked_user_id);
alter table public.member_blocks enable row level security;
revoke all on public.member_blocks from anon, authenticated;
grant select, delete on public.member_blocks to authenticated;
grant insert (user_id, blocked_user_id) on public.member_blocks to authenticated;
grant all on public.member_blocks to service_role;
create policy blocks_select_own on public.member_blocks
  for select to authenticated using (user_id = (select auth.uid()));
create policy blocks_delete_own on public.member_blocks
  for delete to authenticated using (user_id = (select auth.uid()));
-- Only someone in the same family.
create policy blocks_insert_own on public.member_blocks
  for insert to authenticated with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.family_memberships m
      where m.user_id = blocked_user_id and public.is_space_member(m.space_id)
    )
  );

-- The same access rules as 0003, minus what comes from a member I hid.
create or replace function public.can_access_story(p_story_id uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.stories s
    where s.id = p_story_id
      and public.is_space_member(s.space_id)
      and (
        s.created_by = auth.uid()
        or (s.visibility in ('selected', 'family')
            and exists (
              select 1 from public.story_recipients r
              where r.story_id = s.id and r.grantee_user_id = auth.uid())
            and not exists (
              select 1 from public.member_blocks b
              where b.user_id = auth.uid() and b.blocked_user_id = s.created_by))
      )
  );
$$;

create or replace function public.can_access_photo(p_photo_id uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.photos p
    where p.id = p_photo_id
      and public.is_space_member(p.space_id)
      and (
        p.uploaded_by = auth.uid()
        or (p.visibility = 'family'
            and exists (
              select 1 from public.photo_recipients r
              where r.photo_id = p.id and r.grantee_user_id = auth.uid())
            and not exists (
              select 1 from public.member_blocks b
              where b.user_id = auth.uid() and b.blocked_user_id = p.uploaded_by))
      )
  );
$$;

-- ---------- 3. reports ----------
-- The report outlives the accounts and the content in it: the ids stay, the
-- link to the reporter is dropped with their account.
create table public.content_reports (
  id               uuid primary key default gen_random_uuid(),
  reporter_id      uuid references auth.users (id) on delete set null,
  reported_user_id uuid references auth.users (id) on delete set null,
  target_type      text not null check (target_type in ('story', 'photo', 'person', 'member')),
  target_id        uuid not null,
  reason           text not null check (reason in ('harmful', 'privacy', 'harassment', 'sexual', 'child_safety', 'other')),
  note             text check (char_length(note) <= 500),
  status           text not null default 'open' check (status in ('open', 'closed')),
  created_at       timestamptz not null default now(),
  closed_at        timestamptz
);
-- One open report per person and thing.
create unique index content_reports_open_idx
  on public.content_reports (reporter_id, target_type, target_id) where status = 'open';
create index content_reports_status_idx on public.content_reports (status, created_at);
alter table public.content_reports enable row level security;
revoke all on public.content_reports from anon, authenticated;
grant all on public.content_reports to service_role;

create or replace function public.report_content(
  p_type text, p_target uuid, p_reason text, p_note text default null
)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_owner uuid;
  v_found boolean := false;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
begin
  if v_me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  if p_type is null or p_type not in ('story', 'photo', 'person', 'member')
     or p_reason is null
     or p_reason not in ('harmful', 'privacy', 'harassment', 'sexual', 'child_safety', 'other')
     or char_length(v_note) > 500 then
    raise exception 'invalid_report' using errcode = '22023';
  end if;
  -- Only what the caller can see: the answer is the same for "hidden" and
  -- "doesn't exist".
  if p_type = 'story' then
    select true, s.created_by into v_found, v_owner from public.stories s
    where s.id = p_target and public.can_access_story(s.id);
  elsif p_type = 'photo' then
    select true, f.uploaded_by into v_found, v_owner from public.photos f
    where f.id = p_target and public.can_access_photo(f.id);
  elsif p_type = 'person' then
    select true, p.created_by into v_found, v_owner from public.persons p
    where p.id = p_target and public.is_space_member(p.space_id);
  else
    select true, m.user_id into v_found, v_owner from public.family_memberships m
    where m.user_id = p_target and m.user_id <> v_me and public.is_space_member(m.space_id)
    limit 1;
  end if;
  if not coalesce(v_found, false) then
    raise exception 'report_target_not_found' using errcode = 'P0002';
  end if;
  if (select count(*) from public.content_reports r
      where r.reporter_id = v_me and r.created_at > now() - interval '1 day') >= 50 then
    raise exception 'too_many_reports' using errcode = '22023';
  end if;
  insert into public.content_reports
    (reporter_id, reported_user_id, target_type, target_id, reason, note)
  values (v_me, v_owner, p_type, p_target, p_reason, v_note)
  on conflict (reporter_id, target_type, target_id) where status = 'open' do nothing;
end;
$$;
revoke execute on function public.report_content(text, uuid, text, text) from public, anon;
grant execute on function public.report_content(text, uuid, text, text) to authenticated;

-- For the daily check (.github/workflows/reports-check.yml): a number only.
create or replace function public.open_report_count()
returns bigint
language sql stable security definer
set search_path = ''
as $$ select count(*) from public.content_reports where status = 'open'; $$;
revoke execute on function public.open_report_count() from public, anon, authenticated;
grant execute on function public.open_report_count() to service_role;

-- ---------- 4. an empty family is deleted ----------
-- Runs after memberships_promote_owner (same event, alphabetical order).
-- The lock makes two last members leaving together, or someone joining at
-- the same moment, wait: the check below then sees what really happened.
create or replace function public.remove_empty_family()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  perform 1 from public.family_spaces where id = old.space_id for update;
  if found and not exists (
    select 1 from public.family_memberships where space_id = old.space_id
  ) then
    delete from public.family_spaces where id = old.space_id;
  end if;
  return null;
end;
$$;
revoke execute on function public.remove_empty_family() from public, anon, authenticated;

drop trigger if exists memberships_remove_empty_family on public.family_memberships;
create trigger memberships_remove_empty_family
  after delete on public.family_memberships
  for each row execute function public.remove_empty_family();

-- Families where this member is the only one left: they go with the account.
create or replace function public.families_only_of_user(p_user_id uuid)
returns table (space_id uuid)
language sql stable security definer
set search_path = ''
as $$
  select m.space_id from public.family_memberships m
  where m.user_id = p_user_id
    and not exists (
      select 1 from public.family_memberships o
      where o.space_id = m.space_id and o.user_id <> p_user_id);
$$;

-- Every file of a family that no longer exists; nothing while it does.
create or replace function public.storage_objects_of_deleted_family(p_space_id uuid)
returns table (bucket_id text, name text)
language sql stable security definer
set search_path = ''
as $$
  select o.bucket_id, o.name from storage.objects o
  where o.bucket_id in ('story-audio', 'family-photos')
    and public.storage_space_id(o.name) = p_space_id
    and not exists (select 1 from public.family_spaces f where f.id = p_space_id);
$$;

-- True when the family was deleted because this was its last member.
create or replace function public.leave_family_as(p_user_id uuid, p_space_id uuid)
returns boolean
language plpgsql security definer
set search_path = ''
as $$
begin
  delete from public.family_memberships
  where user_id = p_user_id and space_id = p_space_id;
  if not found then
    raise exception 'membership_not_found' using errcode = 'P0002';
  end if;
  return not exists (select 1 from public.family_spaces where id = p_space_id);
end;
$$;

-- Families left empty before this migration, for the owner to decide on.
create or replace function public.empty_family_count()
returns bigint
language sql stable security definer
set search_path = ''
as $$
  select count(*) from public.family_spaces f
  where not exists (select 1 from public.family_memberships m where m.space_id = f.id);
$$;

revoke execute on function public.families_only_of_user(uuid) from public, anon, authenticated;
revoke execute on function public.storage_objects_of_deleted_family(uuid) from public, anon, authenticated;
revoke execute on function public.leave_family_as(uuid, uuid) from public, anon, authenticated;
revoke execute on function public.empty_family_count() from public, anon, authenticated;
grant execute on function public.families_only_of_user(uuid) to service_role;
grant execute on function public.storage_objects_of_deleted_family(uuid) to service_role;
grant execute on function public.leave_family_as(uuid, uuid) to service_role;
grant execute on function public.empty_family_count() to service_role;
