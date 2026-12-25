-- Spec 17: push notifications.
--  * push_tokens: one row per phone that may be notified. A member reads and
--    deletes only their own rows; writing goes through register_push_token,
--    because a phone that changes account must move its token to the new
--    member without anyone being able to read or edit someone else's rows.
--    The token itself is the proof: it is long, random and only ever known to
--    that phone and this table.
--  * push_sent: what was already notified, so a (story, recipient) pair is
--    told once. Server only.
-- No trigger here on purpose: a failing trigger could break sharing a story.
-- The database webhooks that call the `notify` function are set up in the
-- dashboard (docs/release.md, "Push notifications").
-- Additive only: the app versions already in the stores keep working.

create table public.push_tokens (
  token      text primary key check (char_length(token) between 16 and 4096),
  user_id    uuid not null default auth.uid() references auth.users (id) on delete cascade,
  platform   text not null check (platform in ('ios', 'android')),
  locale     text not null check (locale in ('ar', 'en')),
  show_names boolean not null default false,
  updated_at timestamptz not null default now()
);
create index push_tokens_user_idx on public.push_tokens (user_id);

alter table public.push_tokens enable row level security;
revoke all on public.push_tokens from anon, authenticated;
grant select, delete on public.push_tokens to authenticated;
grant all on public.push_tokens to service_role;

create policy push_tokens_select_own on public.push_tokens
  for select to authenticated using (user_id = (select auth.uid()));
create policy push_tokens_delete_own on public.push_tokens
  for delete to authenticated using (user_id = (select auth.uid()));

-- security definer: moving a token from the account that used this phone
-- before needs to touch a row the caller can't see.
create or replace function public.register_push_token(
  p_token text,
  p_platform text,
  p_locale text,
  p_show_names boolean default false
)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  if p_token is null or char_length(p_token) not between 16 and 4096
     or p_platform is null or p_platform not in ('ios', 'android')
     or p_locale is null or p_locale not in ('ar', 'en') then
    -- No values in the message: it may end up in a log.
    raise exception 'invalid_push_token' using errcode = '22023';
  end if;
  insert into public.push_tokens as t
    (token, user_id, platform, locale, show_names, updated_at)
  values
    (p_token, v_user, p_platform, p_locale, coalesce(p_show_names, false), clock_timestamp())
  on conflict (token) do update set
    user_id = excluded.user_id,
    platform = excluded.platform,
    locale = excluded.locale,
    show_names = excluded.show_names,
    updated_at = excluded.updated_at;
  -- At most 10 phones a member: the ones not seen longest go.
  delete from public.push_tokens
  where token in (
    select t.token from public.push_tokens t
    where t.user_id = v_user
    order by (t.token = p_token) desc, t.updated_at desc
    offset 10
  );
end;
$$;

create or replace function public.unregister_push_token(p_token text)
returns void
language sql security definer
set search_path = ''
as $$
  delete from public.push_tokens
  where token = p_token and user_id = auth.uid();
$$;

revoke execute on function public.register_push_token(text, text, text, boolean) from public, anon;
grant execute on function public.register_push_token(text, text, text, boolean) to authenticated;
revoke execute on function public.unregister_push_token(text) from public, anon;
grant execute on function public.unregister_push_token(text) to authenticated;

-- One message per (kind, subject, recipient). subject_id is a story or a
-- membership, so it has no foreign key.
create table public.push_sent (
  kind         text not null check (kind in ('new_story', 'member_joined')),
  subject_id   uuid not null,
  recipient_id uuid not null references auth.users (id) on delete cascade,
  sent_at      timestamptz not null default now(),
  primary key (kind, subject_id, recipient_id)
);
create index push_sent_recipient_idx on public.push_sent (recipient_id);

alter table public.push_sent enable row level security;
revoke all on public.push_sent from anon, authenticated;
grant all on public.push_sent to service_role;
