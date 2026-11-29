-- 0002_events.sql
-- Purpose: events and event_members with RLS, membership helpers, the
--          invite-code generator and the functions the app calls
--          (create_event, join_event_by_code, get_event_preview_by_code,
--          leave_event); profiles become readable by co-members.
-- Depends on: 0001_profiles.sql.
-- Run order: 2 (after 0001_profiles.sql). Re-runnable.
--
-- Business failures are raised as exception messages with stable codes;
-- the Dart repositories map them to the sealed failure types
-- (lib/features/events/data/supabase_event_errors.dart):
--   NOT_AUTHENTICATED   no signed-in user
--   EVENT_NOT_FOUND     no event with this id / code (or not visible)
--   NOT_OWNER           only the owner may do this
--   NOT_MEMBER          the caller is not a member
--   OWNER_CANNOT_LEAVE  the owner can't leave (only delete)
--   INVALID_CODE        the invite code is malformed
--   IMMUTABLE_FIELD     id, owner_id, invite_code, created_at can't change
--   NON_ZERO_BALANCE    leaving with an open balance (added in 7c)
--
-- No client inserts into events or event_members: only through the
-- security definer functions below.

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------- tables

create table if not exists public.events (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  -- Mirrors EventDraft: title 3-60, description <= 500, location <= 100.
  title text not null check (char_length(title) between 3 and 60),
  description text check (description is null or char_length(description) <= 500),
  location text check (location is null or char_length(location) <= 100),
  -- Exactly the Dart EventCategory names.
  category text not null check (
    category in ('picnic', 'camp', 'birthday', 'houseParty', 'movieNight', 'other')
  ),
  -- Same alphabet as InviteCode.alphabet in Dart (no 0 O 1 I L).
  invite_code text not null check (invite_code ~ '^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{6}$'),
  -- Kuruş.
  budget_per_person bigint check (budget_per_person is null or budget_per_person >= 0),
  -- The foreign key to time_options is added in 7b.
  chosen_option_id uuid,
  chosen_time timestamptz,
  -- Set when the owner marks the event finished, cleared on reopen.
  finished_at timestamptz,
  created_at timestamptz not null default now(),
  constraint events_chosen_together check ((chosen_option_id is null) = (chosen_time is null))
);

create unique index if not exists events_invite_code_key on public.events (invite_code);
create index if not exists events_owner_id_idx on public.events (owner_id);

create table if not exists public.event_members (
  event_id uuid not null references public.events (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  role text not null check (role in ('owner', 'member')),
  rsvp text not null default 'pending' check (rsvp in ('pending', 'yes', 'no', 'maybe')),
  joined_at timestamptz not null default now(),
  primary key (event_id, user_id)
);

-- event_id lookups use the primary key; user_id needs its own index.
create index if not exists event_members_user_id_idx on public.event_members (user_id);

alter table public.events enable row level security;
alter table public.event_members enable row level security;

-- ---------------------------------------------------------------- grants

revoke all on public.events from anon, authenticated;
grant select, delete on public.events to authenticated;
-- chosen_option_id / chosen_time are set by the poll functions (7b).
grant update (title, description, location, category, budget_per_person, finished_at)
  on public.events to authenticated;

revoke all on public.event_members from anon, authenticated;
grant select on public.event_members to authenticated;
-- Members change only their rsvp; role, user and event are immutable.
grant update (rsvp) on public.event_members to authenticated;

-- --------------------------------------------------------------- helpers
-- security definer so policies can check membership without RLS recursion.

create or replace function public.is_event_member(p_event_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.event_members m
    where m.event_id = p_event_id and m.user_id = (select auth.uid())
  );
$$;

create or replace function public.is_event_owner(p_event_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.events e
    where e.id = p_event_id and e.owner_id = (select auth.uid())
  );
$$;

-- True when the caller and p_user_id are members of at least one common
-- event (for reading co-members' profiles).
create or replace function public.shares_event_with(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.event_members mine
    join public.event_members theirs on theirs.event_id = mine.event_id
    where mine.user_id = (select auth.uid()) and theirs.user_id = p_user_id
  );
$$;

revoke execute on function public.is_event_member(uuid) from public, anon;
grant execute on function public.is_event_member(uuid) to authenticated;
revoke execute on function public.is_event_owner(uuid) from public, anon;
grant execute on function public.is_event_owner(uuid) to authenticated;
revoke execute on function public.shares_event_with(uuid) from public, anon;
grant execute on function public.shares_event_with(uuid) to authenticated;

-- -------------------------------------------------------------- policies

-- Events: visible to members only.
drop policy if exists events_select_member on public.events;
create policy events_select_member on public.events
  for select to authenticated
  using (public.is_event_member(id));

-- Events: only the owner edits (columns limited by the grant).
drop policy if exists events_update_owner on public.events;
create policy events_update_owner on public.events
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

-- Events: only the owner deletes (members cascade).
drop policy if exists events_delete_owner on public.events;
create policy events_delete_owner on public.events
  for delete to authenticated
  using (owner_id = (select auth.uid()));

-- Members: visible to the event's members.
drop policy if exists event_members_select_member on public.event_members;
create policy event_members_select_member on public.event_members
  for select to authenticated
  using (public.is_event_member(event_id));

-- Members: I update only my own row (only rsvp, by the grant).
drop policy if exists event_members_update_own on public.event_members;
create policy event_members_update_own on public.event_members
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- Profiles: mine, or of someone I share an event with (replaces the
-- owner-only policy of 0001).
drop policy if exists profiles_select_own on public.profiles;
drop policy if exists profiles_select_own_or_co_member on public.profiles;
create policy profiles_select_own_or_co_member on public.profiles
  for select to authenticated
  using (id = (select auth.uid()) or public.shares_event_with(id));

-- ------------------------------------------------- immutable event fields

create or replace function public.events_guard_immutable()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.id is distinct from old.id
     or new.owner_id is distinct from old.owner_id
     or new.invite_code is distinct from old.invite_code
     or new.created_at is distinct from old.created_at then
    raise exception 'IMMUTABLE_FIELD';
  end if;
  return new;
end;
$$;

-- Trigger function: not callable by clients.
revoke execute on function public.events_guard_immutable() from public, anon, authenticated;

drop trigger if exists events_guard_immutable on public.events;
create trigger events_guard_immutable
  before update on public.events
  for each row execute function public.events_guard_immutable();

-- ---------------------------------------------------------- invite codes

-- 6 characters from a cryptographically secure source (pgcrypto).
-- The alphabet must equal InviteCode.alphabet in
-- lib/features/events/domain/invite_code.dart (no look-alikes 0 O 1 I L).
create or replace function public.generate_invite_code()
returns text
language plpgsql
volatile
set search_path = ''
as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  code text := '';
  b int;
begin
  while char_length(code) < 6 loop
    b := get_byte(extensions.gen_random_bytes(1), 0);
    -- 248 = 8 * 31: higher bytes are rejected so every character is
    -- equally likely.
    if b < 248 then
      code := code || substr(alphabet, (b % 31) + 1, 1);
    end if;
  end loop;
  return code;
end;
$$;

-- Internal: used by create_event only.
revoke execute on function public.generate_invite_code() from public, anon, authenticated;

-- ------------------------------------------------------------- functions

-- Creates the event and its owner member (rsvp yes) in one transaction
-- with a unique invite code (retried on collision). Returns the event.
create or replace function public.create_event(
  p_title text,
  p_description text default null,
  p_location text default null,
  p_category text default 'other',
  p_budget_per_person bigint default null
)
returns public.events
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_event public.events;
  v_attempts int := 0;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  loop
    begin
      insert into public.events (
        owner_id, title, description, location, category, invite_code, budget_per_person
      )
      values (
        v_uid,
        btrim(p_title),
        nullif(btrim(p_description), ''),
        nullif(btrim(p_location), ''),
        p_category,
        public.generate_invite_code(),
        p_budget_per_person
      )
      returning * into v_event;
      exit;
    exception when unique_violation then
      v_attempts := v_attempts + 1;
      if v_attempts >= 20 then
        raise;
      end if;
    end;
  end loop;

  insert into public.event_members (event_id, user_id, role, rsvp)
  values (v_event.id, v_uid, 'owner', 'yes');

  return v_event;
end;
$$;

-- Joins by invite code (normalized: spaces removed, upper-cased).
-- Idempotent for existing members; new members start with rsvp pending.
-- Returns the event id.
create or replace function public.join_event_by_code(p_code text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_code text := upper(regexp_replace(coalesce(p_code, ''), '\s', '', 'g'));
  v_event_id uuid;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if v_code !~ '^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{6}$' then
    raise exception 'INVALID_CODE';
  end if;
  select e.id into v_event_id from public.events e where e.invite_code = v_code;
  if not found then
    raise exception 'EVENT_NOT_FOUND';
  end if;
  insert into public.event_members (event_id, user_id, role, rsvp)
  values (v_event_id, v_uid, 'member', 'pending')
  on conflict (event_id, user_id) do nothing;
  return v_event_id;
end;
$$;

-- What a non-member may see before joining: title, category, owner name,
-- member count and whether I'm already a member. event_id is returned only
-- to members (null otherwise), so the code doesn't reveal the event's id.
create or replace function public.get_event_preview_by_code(p_code text)
returns table (
  event_id uuid,
  title text,
  category text,
  owner_name text,
  member_count integer,
  is_member boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_uid uuid := (select auth.uid());
  v_code text := upper(regexp_replace(coalesce(p_code, ''), '\s', '', 'g'));
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if v_code !~ '^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{6}$' then
    raise exception 'INVALID_CODE';
  end if;
  return query
    select
      case when mine.user_id is not null then e.id end,
      e.title,
      e.category,
      p.full_name,
      (select count(*)::integer from public.event_members m where m.event_id = e.id),
      mine.user_id is not null
    from public.events e
    join public.profiles p on p.id = e.owner_id
    left join public.event_members mine
      on mine.event_id = e.id and mine.user_id = v_uid
    where e.invite_code = v_code;
  if not found then
    raise exception 'EVENT_NOT_FOUND';
  end if;
end;
$$;

-- Leaves an event. The owner can't leave (only delete).
-- 7c: replace this function (create or replace) and raise
-- 'NON_ZERO_BALANCE' when the caller's expense balance in the event is not
-- zero, before the delete below.
create or replace function public.leave_event(p_event_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_role text;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select m.role into v_role
  from public.event_members m
  where m.event_id = p_event_id and m.user_id = v_uid;
  if not found then
    raise exception 'NOT_MEMBER';
  end if;
  if v_role = 'owner' then
    raise exception 'OWNER_CANNOT_LEAVE';
  end if;
  delete from public.event_members m
  where m.event_id = p_event_id and m.user_id = v_uid;
end;
$$;

revoke execute on function public.create_event(text, text, text, text, bigint) from public, anon;
grant execute on function public.create_event(text, text, text, text, bigint) to authenticated;
revoke execute on function public.join_event_by_code(text) from public, anon;
grant execute on function public.join_event_by_code(text) to authenticated;
revoke execute on function public.get_event_preview_by_code(text) from public, anon;
grant execute on function public.get_event_preview_by_code(text) to authenticated;
revoke execute on function public.leave_event(uuid) from public, anon;
grant execute on function public.leave_event(uuid) to authenticated;

-- -------------------------------------------------------------- realtime
-- Deletes must be streamed too (leaving, deleting an event).

alter table public.events replica identity full;
alter table public.event_members replica identity full;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'events'
  ) then
    alter publication supabase_realtime add table public.events;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'event_members'
  ) then
    alter publication supabase_realtime add table public.event_members;
  end if;
end;
$$;
