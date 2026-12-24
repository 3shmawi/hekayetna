-- Spec 09 (and 15): exact dates on a person, and whether the Arabic mercy
-- line ("الله يرحمه") is shown on their remembrance page.
-- Additive only: the app versions already in the stores don't send these
-- columns, so inserts and updates from them keep working. Same access as every
-- other `persons` column (the RLS policies are row-level; there are no
-- column grants), and `sync_manifest` only reads ids and updated_at.
alter table public.persons
  add column if not exists birth_date date,
  add column if not exists death_date date,
  add column if not exists show_mercy_line boolean not null default true;

alter table public.persons drop constraint if exists persons_death_after_birth;
alter table public.persons add constraint persons_death_after_birth
  check (death_date is null or birth_date is null or death_date >= birth_date);

-- "Not in the future" is a trigger, not a CHECK: a CHECK must give the same
-- answer for a row forever (Postgres assumes it is immutable and re-runs it
-- on restore), and current_date does not. The trigger judges a date only when
-- it is written. One day of slack: a phone east of the server is already on
-- tomorrow.
create or replace function public.check_person_dates()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.birth_date > current_date + 1 or new.death_date > current_date + 1 then
    raise exception 'person dates cannot be in the future'
      using errcode = 'check_violation';
  end if;
  return new;
end;
$$;
revoke execute on function public.check_person_dates() from public, anon, authenticated;

drop trigger if exists persons_check_dates on public.persons;
create trigger persons_check_dates
  before insert or update of birth_date, death_date on public.persons
  for each row execute function public.check_person_dates();
