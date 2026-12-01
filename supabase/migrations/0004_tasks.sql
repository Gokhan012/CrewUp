create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events (id) on delete cascade,
  title text not null check (char_length(title) between 2 and 60),
  category text not null check (
    category in ('food', 'drinks', 'equipment', 'transport', 'other')
  ),
  note text check (note is null or char_length(note) between 1 and 200),
  created_by uuid not null references public.profiles (id) on delete cascade,
  assignee_id uuid references public.profiles (id) on delete set null,
  done boolean not null default false,
  done_at timestamptz,
  created_at timestamptz not null default now(),
  constraint tasks_done_at_together check (done = (done_at is not null))
);

create index if not exists tasks_event_id_idx on public.tasks (event_id);
create index if not exists tasks_assignee_id_idx on public.tasks (assignee_id);
create index if not exists tasks_created_by_idx on public.tasks (created_by);

alter table public.tasks enable row level security;

revoke all on public.tasks from anon, authenticated;
grant select on public.tasks to authenticated;

drop policy if exists tasks_select_member on public.tasks;
create policy tasks_select_member on public.tasks
  for select to authenticated
  using (public.is_event_member(event_id));

create or replace function public.task_check_input(
  p_title text,
  p_category text,
  p_note text
)
returns void
language plpgsql
immutable
set search_path = ''
as $$
begin
  if p_title is null
     or char_length(btrim(p_title)) not between 2 and 60
     or p_category is null
     or p_category not in ('food', 'drinks', 'equipment', 'transport', 'other')
     or char_length(coalesce(btrim(p_note), '')) > 200 then
    raise exception 'INVALID_INPUT';
  end if;
end;
$$;

revoke execute on function public.task_check_input(text, text, text) from public, anon, authenticated;

create or replace function public.add_task(
  p_event_id uuid,
  p_title text,
  p_category text,
  p_note text default null
)
returns public.tasks
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_member public.event_members;
  v_task public.tasks;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if not exists (select 1 from public.events e where e.id = p_event_id) then
    raise exception 'EVENT_NOT_FOUND';
  end if;
  select * into v_member
  from public.event_members m
  where m.event_id = p_event_id and m.user_id = v_uid;
  if not found then
    raise exception 'NOT_MEMBER';
  end if;
  if v_member.rsvp = 'no' and v_member.role <> 'owner' then
    raise exception 'DECLINED_CANT_ADD';
  end if;
  perform public.task_check_input(p_title, p_category, p_note);
  insert into public.tasks (event_id, title, category, note, created_by)
  values (p_event_id, btrim(p_title), p_category, nullif(btrim(p_note), ''), v_uid)
  returning * into v_task;
  return v_task;
end;
$$;

create or replace function public.update_task(
  p_task_id uuid,
  p_title text,
  p_category text,
  p_note text default null
)
returns public.tasks
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_task public.tasks;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select * into v_task from public.tasks t where t.id = p_task_id for update;
  if not found then
    raise exception 'TASK_NOT_FOUND';
  end if;
  if not exists (
    select 1 from public.event_members m
    where m.event_id = v_task.event_id and m.user_id = v_uid
  ) then
    raise exception 'NOT_MEMBER';
  end if;
  if v_task.created_by <> v_uid and not exists (
    select 1 from public.events e where e.id = v_task.event_id and e.owner_id = v_uid
  ) then
    raise exception 'NOT_CREATOR_OR_OWNER';
  end if;
  perform public.task_check_input(p_title, p_category, p_note);
  update public.tasks t
  set title = btrim(p_title), category = p_category, note = nullif(btrim(p_note), '')
  where t.id = p_task_id
  returning * into v_task;
  return v_task;
end;
$$;

create or replace function public.delete_task(p_task_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_task public.tasks;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select * into v_task from public.tasks t where t.id = p_task_id for update;
  if not found then
    raise exception 'TASK_NOT_FOUND';
  end if;
  if not exists (
    select 1 from public.event_members m
    where m.event_id = v_task.event_id and m.user_id = v_uid
  ) then
    raise exception 'NOT_MEMBER';
  end if;
  if v_task.created_by <> v_uid and not exists (
    select 1 from public.events e where e.id = v_task.event_id and e.owner_id = v_uid
  ) then
    raise exception 'NOT_CREATOR_OR_OWNER';
  end if;
  delete from public.tasks t where t.id = p_task_id;
end;
$$;

create or replace function public.claim_task(p_task_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_task public.tasks;
  v_rsvp text;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select * into v_task from public.tasks t where t.id = p_task_id for update;
  if not found then
    raise exception 'TASK_NOT_FOUND';
  end if;
  select m.rsvp into v_rsvp
  from public.event_members m
  where m.event_id = v_task.event_id and m.user_id = v_uid;
  if not found then
    raise exception 'NOT_MEMBER';
  end if;
  if v_rsvp = 'no' then
    raise exception 'DECLINED_CANT_CLAIM';
  end if;
  if v_task.assignee_id is not null then
    raise exception 'TASK_ALREADY_CLAIMED';
  end if;
  update public.tasks t set assignee_id = v_uid where t.id = p_task_id;
end;
$$;

create or replace function public.release_task(p_task_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_task public.tasks;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select * into v_task from public.tasks t where t.id = p_task_id for update;
  if not found then
    raise exception 'TASK_NOT_FOUND';
  end if;
  if v_task.assignee_id is distinct from v_uid then
    raise exception 'NOT_ASSIGNEE';
  end if;
  if v_task.done then
    raise exception 'TASK_DONE';
  end if;
  update public.tasks t set assignee_id = null where t.id = p_task_id;
end;
$$;

create or replace function public.set_task_done(p_task_id uuid, p_done boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_task public.tasks;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select * into v_task from public.tasks t where t.id = p_task_id for update;
  if not found then
    raise exception 'TASK_NOT_FOUND';
  end if;
  if v_task.assignee_id is distinct from v_uid and not exists (
    select 1 from public.events e where e.id = v_task.event_id and e.owner_id = v_uid
  ) then
    raise exception 'NOT_ASSIGNEE_OR_OWNER';
  end if;
  update public.tasks t
  set done = coalesce(p_done, false),
      done_at = case when coalesce(p_done, false) then now() end
  where t.id = p_task_id;
end;
$$;

revoke execute on function public.add_task(uuid, text, text, text) from public, anon;
grant execute on function public.add_task(uuid, text, text, text) to authenticated;
revoke execute on function public.update_task(uuid, text, text, text) from public, anon;
grant execute on function public.update_task(uuid, text, text, text) to authenticated;
revoke execute on function public.delete_task(uuid) from public, anon;
grant execute on function public.delete_task(uuid) to authenticated;
revoke execute on function public.claim_task(uuid) from public, anon;
grant execute on function public.claim_task(uuid) to authenticated;
revoke execute on function public.release_task(uuid) from public, anon;
grant execute on function public.release_task(uuid) to authenticated;
revoke execute on function public.set_task_done(uuid, boolean) from public, anon;
grant execute on function public.set_task_done(uuid, boolean) to authenticated;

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
  update public.tasks t
  set assignee_id = null
  where t.event_id = p_event_id and t.assignee_id = v_uid;
  delete from public.time_votes v
  where v.event_id = p_event_id and v.user_id = v_uid;
  delete from public.event_members m
  where m.event_id = p_event_id and m.user_id = v_uid;
end;
$$;

revoke execute on function public.leave_event(uuid) from public, anon;
grant execute on function public.leave_event(uuid) to authenticated;

alter table public.tasks replica identity full;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'tasks'
  ) then
    alter publication supabase_realtime add table public.tasks;
  end if;
end;
$$;
