create extension if not exists pgcrypto with schema extensions;

create table if not exists public.events (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  title text not null check (char_length(title) between 3 and 60),
  description text check (description is null or char_length(description) <= 500),
  location text check (location is null or char_length(location) <= 100),
  category text not null check (
    category in ('picnic', 'camp', 'birthday', 'houseParty', 'movieNight', 'other')
  ),
  invite_code text not null check (invite_code ~ '^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{6}$'),
  budget_per_person bigint check (budget_per_person is null or budget_per_person >= 0),
  chosen_option_id uuid,
  chosen_time timestamptz,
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

create index if not exists event_members_user_id_idx on public.event_members (user_id);

alter table public.events enable row level security;
alter table public.event_members enable row level security;

revoke all on public.events from anon, authenticated;
grant select, delete on public.events to authenticated;
grant update (title, description, location, category, budget_per_person, finished_at)
  on public.events to authenticated;

revoke all on public.event_members from anon, authenticated;
grant select on public.event_members to authenticated;
grant update (rsvp) on public.event_members to authenticated;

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

drop policy if exists events_select_member on public.events;
create policy events_select_member on public.events
  for select to authenticated
  using (public.is_event_member(id));

drop policy if exists events_update_owner on public.events;
create policy events_update_owner on public.events
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

drop policy if exists events_delete_owner on public.events;
create policy events_delete_owner on public.events
  for delete to authenticated
  using (owner_id = (select auth.uid()));

drop policy if exists event_members_select_member on public.event_members;
create policy event_members_select_member on public.event_members
  for select to authenticated
  using (public.is_event_member(event_id));

drop policy if exists event_members_update_own on public.event_members;
create policy event_members_update_own on public.event_members
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists profiles_select_own on public.profiles;
drop policy if exists profiles_select_own_or_co_member on public.profiles;
create policy profiles_select_own_or_co_member on public.profiles
  for select to authenticated
  using (id = (select auth.uid()) or public.shares_event_with(id));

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

revoke execute on function public.events_guard_immutable() from public, anon, authenticated;

drop trigger if exists events_guard_immutable on public.events;
create trigger events_guard_immutable
  before update on public.events
  for each row execute function public.events_guard_immutable();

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
    if b < 248 then
      code := code || substr(alphabet, (b % 31) + 1, 1);
    end if;
  end loop;
  return code;
end;
$$;

revoke execute on function public.generate_invite_code() from public, anon, authenticated;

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
