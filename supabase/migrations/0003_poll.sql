create table if not exists public.time_options (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events (id) on delete cascade,
  starts_at timestamptz not null,
  created_by uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint time_options_event_starts_key unique (event_id, starts_at)
);

create table if not exists public.time_votes (
  option_id uuid not null references public.time_options (id) on delete cascade,
  event_id uuid not null references public.events (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (option_id, user_id)
);

create index if not exists time_votes_event_id_idx on public.time_votes (event_id);
create index if not exists time_votes_user_id_idx on public.time_votes (user_id);

alter table public.time_options enable row level security;
alter table public.time_votes enable row level security;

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

create index if not exists events_chosen_option_id_idx on public.events (chosen_option_id);

revoke all on public.time_options from anon, authenticated;
grant select on public.time_options to authenticated;

revoke all on public.time_votes from anon, authenticated;
grant select on public.time_votes to authenticated;

drop policy if exists time_options_select_member on public.time_options;
create policy time_options_select_member on public.time_options
  for select to authenticated
  using (public.is_event_member(event_id));

drop policy if exists time_votes_select_member on public.time_votes;
create policy time_votes_select_member on public.time_votes
  for select to authenticated
  using (public.is_event_member(event_id));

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
  if (select count(*) from public.time_options o where o.event_id = p_event_id) >= 10 then
    raise exception 'TOO_MANY_OPTIONS';
  end if;
  insert into public.time_options (event_id, starts_at, created_by)
  values (p_event_id, v_start, v_uid)
  returning * into v_option;
  return v_option;
end;
$$;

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
