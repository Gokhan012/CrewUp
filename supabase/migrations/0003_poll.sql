-- 0003_poll.sql
-- Purpose: the time poll. time_options and time_votes with RLS, the
--          foreign key events.chosen_option_id -> time_options, and the
--          functions the app calls (add_time_option, remove_time_option,
--          toggle_time_vote, choose_time_option, clear_chosen_time).
-- Depends on: 0001_profiles.sql, 0002_events.sql (is_event_member,
--             events.chosen_option_id / chosen_time).
-- Run order: 3 (after 0002_events.sql, before 0004_tasks.sql). Re-runnable.
--
-- Rules mirror FakePollRepository / PollRules (Dart checks them first;
-- these functions are the second line of defense):
--   - only the event owner adds/removes options and chooses/clears the time;
--   - only members vote; approval voting (a yes-only toggle);
--   - at most 10 options per event, minute precision, no duplicates, no
--     time that is not in the future;
--   - closed poll: while events.chosen_option_id is set, no option can be
--     added or removed, no vote can change and no other time can be chosen.
--
-- Business failures are raised as exception messages with stable codes;
-- the Dart repository maps them to PollFailure
-- (lib/features/poll/data/supabase_poll_errors.dart):
--   NOT_AUTHENTICATED   no signed-in user
--   EVENT_NOT_FOUND     no event with this id
--   OPTION_NOT_FOUND    no option with this id (in this event)
--   NOT_OWNER           only the event owner may do this
--   NOT_MEMBER          only members vote
--   POLL_CLOSED         a time is chosen; clear it first
--   INVALID_TIME        the time is missing or not in the future
--   DUPLICATE_OPTION    the event already has this time
--   TOO_MANY_OPTIONS    the event already has 10 options
--
-- No client writes on either table: only through the functions below.

-- ---------------------------------------------------------------- tables

create table if not exists public.time_options (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events (id) on delete cascade,
  -- Minute precision (date_trunc in add_time_option).
  starts_at timestamptz not null,
  created_by uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  -- Also the index for event_id lookups (leading column).
  constraint time_options_event_starts_key unique (event_id, starts_at)
);

-- event_id is copied from the option by toggle_time_vote (the only
-- writer), so it always equals the option's event; it keeps RLS and the
-- realtime filter on a plain column.
create table if not exists public.time_votes (
  option_id uuid not null references public.time_options (id) on delete cascade,
  event_id uuid not null references public.events (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  -- Vote order (the voter list is shown in this order).
  created_at timestamptz not null default now(),
  primary key (option_id, user_id)
);

create index if not exists time_votes_event_id_idx on public.time_votes (event_id);
create index if not exists time_votes_user_id_idx on public.time_votes (user_id);

alter table public.time_options enable row level security;
alter table public.time_votes enable row level security;

-- The chosen option of an event. Default NO ACTION (not restrict, not set
-- null): deleting the event still cascades to its options, while deleting
-- the chosen option alone is rejected (remove_time_option refuses earlier
-- with POLL_CLOSED). The events_chosen_together check of 0002 stays.
do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'events_chosen_option_id_fkey'
      and conrelid = 'public.events'::regclass
  ) then
    alter table public.events
      add constraint events_chosen_option_id_fkey
      foreign key (chosen_option_id) references public.time_options (id);
  end if;
end;
$$;

-- For the foreign key check when an option is deleted.
create index if not exists events_chosen_option_id_idx on public.events (chosen_option_id);

-- ---------------------------------------------------------------- grants

revoke all on public.time_options from anon, authenticated;
grant select on public.time_options to authenticated;

revoke all on public.time_votes from anon, authenticated;
grant select on public.time_votes to authenticated;

-- -------------------------------------------------------------- policies

-- Options: visible to the event's members.
drop policy if exists time_options_select_member on public.time_options;
create policy time_options_select_member on public.time_options
  for select to authenticated
  using (public.is_event_member(event_id));

-- Votes: visible to the event's members.
drop policy if exists time_votes_select_member on public.time_votes;
create policy time_votes_select_member on public.time_votes
  for select to authenticated
  using (public.is_event_member(event_id));

-- ------------------------------------------------------------- functions

-- Adds a candidate time (owner only, open poll only). Returns the option.
create or replace function public.add_time_option(p_event_id uuid, p_starts_at timestamptz)
returns public.time_options
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_event public.events;
  v_start timestamptz := date_trunc('minute', p_starts_at);
  v_option public.time_options;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  -- Locked so concurrent adds can't pass the limit together.
  select * into v_event from public.events e where e.id = p_event_id for update;
  if not found then
    raise exception 'EVENT_NOT_FOUND';
  end if;
  if v_event.owner_id <> v_uid then
    raise exception 'NOT_OWNER';
  end if;
  if v_event.chosen_option_id is not null then
    raise exception 'POLL_CLOSED';
  end if;
  if v_start is null or v_start <= now() then
    raise exception 'INVALID_TIME';
  end if;
  if exists (
    select 1 from public.time_options o
    where o.event_id = p_event_id and o.starts_at = v_start
  ) then
    raise exception 'DUPLICATE_OPTION';
  end if;
  -- PollRules.maxOptions in lib/features/poll/domain/poll.dart.
  if (select count(*) from public.time_options o where o.event_id = p_event_id) >= 10 then
    raise exception 'TOO_MANY_OPTIONS';
  end if;
  insert into public.time_options (event_id, starts_at, created_by)
  values (p_event_id, v_start, v_uid)
  returning * into v_option;
  return v_option;
end;
$$;

-- Removes an option and its votes (owner only, open poll only).
create or replace function public.remove_time_option(p_option_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_event_id uuid;
  v_event public.events;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select o.event_id into v_event_id from public.time_options o where o.id = p_option_id;
  if not found then
    raise exception 'OPTION_NOT_FOUND';
  end if;
  select * into v_event from public.events e where e.id = v_event_id for update;
  if v_event.owner_id <> v_uid then
    raise exception 'NOT_OWNER';
  end if;
  if v_event.chosen_option_id is not null then
    raise exception 'POLL_CLOSED';
  end if;
  delete from public.time_options o where o.id = p_option_id;
end;
$$;

-- Adds my vote, or removes it if present (members only, open poll only).
-- Returns the new state: true = I vote for this option.
create or replace function public.toggle_time_vote(p_option_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_event_id uuid;
  v_chosen uuid;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select o.event_id into v_event_id from public.time_options o where o.id = p_option_id;
  if not found then
    raise exception 'OPTION_NOT_FOUND';
  end if;
  if not exists (
    select 1 from public.event_members m
    where m.event_id = v_event_id and m.user_id = v_uid
  ) then
    raise exception 'NOT_MEMBER';
  end if;
  -- Share lock: choosing a time waits until this vote is done.
  select e.chosen_option_id into v_chosen from public.events e where e.id = v_event_id for share;
  if v_chosen is not null then
    raise exception 'POLL_CLOSED';
  end if;
  delete from public.time_votes v where v.option_id = p_option_id and v.user_id = v_uid;
  if found then
    return false;
  end if;
  insert into public.time_votes (option_id, event_id, user_id)
  values (p_option_id, v_event_id, v_uid)
  on conflict (option_id, user_id) do nothing;
  return true;
end;
$$;

-- Chooses the event's time (owner only, open poll only): chosen_option_id
-- and chosen_time are set together, which closes the poll.
create or replace function public.choose_time_option(p_event_id uuid, p_option_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_event public.events;
  v_starts_at timestamptz;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select * into v_event from public.events e where e.id = p_event_id for update;
  if not found then
    raise exception 'EVENT_NOT_FOUND';
  end if;
  if v_event.owner_id <> v_uid then
    raise exception 'NOT_OWNER';
  end if;
  if v_event.chosen_option_id is not null then
    raise exception 'POLL_CLOSED';
  end if;
  select o.starts_at into v_starts_at
  from public.time_options o
  where o.id = p_option_id and o.event_id = p_event_id;
  if not found then
    raise exception 'OPTION_NOT_FOUND';
  end if;
  update public.events e
  set chosen_option_id = p_option_id, chosen_time = v_starts_at
  where e.id = p_event_id;
end;
$$;

-- Reopens the poll (owner only): clears both columns together. A no-op
-- when no time is chosen, like the fake.
create or replace function public.clear_chosen_time(p_event_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_owner_id uuid;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select e.owner_id into v_owner_id from public.events e where e.id = p_event_id for update;
  if not found then
    raise exception 'EVENT_NOT_FOUND';
  end if;
  if v_owner_id <> v_uid then
    raise exception 'NOT_OWNER';
  end if;
  update public.events e
  set chosen_option_id = null, chosen_time = null
  where e.id = p_event_id;
end;
$$;

revoke execute on function public.add_time_option(uuid, timestamptz) from public, anon;
grant execute on function public.add_time_option(uuid, timestamptz) to authenticated;
revoke execute on function public.remove_time_option(uuid) from public, anon;
grant execute on function public.remove_time_option(uuid) to authenticated;
revoke execute on function public.toggle_time_vote(uuid) from public, anon;
grant execute on function public.toggle_time_vote(uuid) to authenticated;
revoke execute on function public.choose_time_option(uuid, uuid) from public, anon;
grant execute on function public.choose_time_option(uuid, uuid) to authenticated;
revoke execute on function public.clear_chosen_time(uuid) from public, anon;
grant execute on function public.clear_chosen_time(uuid) to authenticated;

-- -------------------------------------------------------------- realtime
-- Deletes must be streamed too (removed options, withdrawn votes).

alter table public.time_options replica identity full;
alter table public.time_votes replica identity full;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'time_options'
  ) then
    alter publication supabase_realtime add table public.time_options;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'time_votes'
  ) then
    alter publication supabase_realtime add table public.time_votes;
  end if;
end;
$$;
