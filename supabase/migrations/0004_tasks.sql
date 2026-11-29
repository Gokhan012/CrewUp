-- 0004_tasks.sql
-- Purpose: "kim ne getiriyor" tasks with RLS and the functions the app
--          calls (add_task, update_task, delete_task, claim_task,
--          release_task, set_task_done); replaces leave_event so leaving
--          frees the caller's tasks and removes their poll votes.
-- Depends on: 0001_profiles.sql, 0002_events.sql (is_event_member),
--             0003_poll.sql (time_votes, used by leave_event).
-- Run order: 4 (after 0003_poll.sql). Re-runnable.
--
-- Rules mirror FakeTaskRepository / TaskDraft (Dart checks the input
-- first; these functions are the second line of defense):
--   - title 2-60 characters, note <= 200 (trimmed, code points); no limit
--     on the number of tasks; duplicate titles are allowed;
--   - add: members whose rsvp is not "no" (the event owner always);
--   - edit / delete: the task's creator or the event owner, still a member;
--   - claim: members whose rsvp is not "no", only an unassigned task;
--   - release: the assignee only, and only while the task isn't done;
--   - done / undone: the assignee or the event owner.
-- Template tasks are applied in Dart (one add_task call per task).
--
-- Writes go through functions, not insert/update/delete policies: RLS can
-- only deny silently (no row / one generic error), while the app shows a
-- different message for each failure below (same as events in 0002).
--
-- Business failures are raised as exception messages with stable codes;
-- the Dart repository maps them to TaskFailure
-- (lib/features/tasks/data/supabase_task_errors.dart):
--   NOT_AUTHENTICATED      no signed-in user
--   EVENT_NOT_FOUND        no event with this id
--   TASK_NOT_FOUND         no task with this id
--   NOT_MEMBER             the caller is not a member of the event
--   DECLINED_CANT_ADD      rsvp "no" members can't add tasks
--   DECLINED_CANT_CLAIM    rsvp "no" members can't claim tasks
--   NOT_CREATOR_OR_OWNER   edit / delete: creator or event owner only
--   TASK_ALREADY_CLAIMED   someone already brings it
--   NOT_ASSIGNEE           release: the assignee only
--   TASK_DONE              a done task can't be released
--   NOT_ASSIGNEE_OR_OWNER  done / undone: the assignee or the event owner
--   INVALID_INPUT          title, category or note out of range
-- leave_event keeps the codes of 0002 (events mapper): NOT_AUTHENTICATED,
-- NOT_MEMBER, OWNER_CANNOT_LEAVE.

-- ---------------------------------------------------------------- tables

create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events (id) on delete cascade,
  -- Mirrors TaskDraft: title 2-60, note <= 200.
  title text not null check (char_length(title) between 2 and 60),
  -- Exactly the Dart TaskCategory names.
  category text not null check (
    category in ('food', 'drinks', 'equipment', 'transport', 'other')
  ),
  note text check (note is null or char_length(note) between 1 and 200),
  created_by uuid not null references public.profiles (id) on delete cascade,
  -- Who brings it; null while nobody has claimed it.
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

-- ---------------------------------------------------------------- grants

revoke all on public.tasks from anon, authenticated;
grant select on public.tasks to authenticated;

-- -------------------------------------------------------------- policies

-- Tasks: visible to the event's members.
drop policy if exists tasks_select_member on public.tasks;
create policy tasks_select_member on public.tasks
  for select to authenticated
  using (public.is_event_member(event_id));

-- --------------------------------------------------------------- helpers

-- Trims and checks a title / category / note like TaskDraft; raises
-- INVALID_INPUT. Internal: used by add_task and update_task only.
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

-- ------------------------------------------------------------- functions

-- Adds a task (members whose rsvp is not "no"; the owner always).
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

-- Edits title, category and note (creator or event owner, still a member).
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

-- Deletes a task (creator or event owner, still a member).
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

-- Takes an unassigned task (members whose rsvp is not "no").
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
  -- Locked so two members can't claim the same task together.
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

-- Gives a task back (the assignee only, and only while it isn't done).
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

-- Marks a task done or not done (the assignee or the event owner).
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

-- ---------------------------------------------------------- leave_event
-- Replaces the 0002 version: same checks, codes and grants. Before the
-- member row goes, the caller's tasks in the event become unassigned
-- (their done state is kept) and the caller's poll votes are removed, so
-- nothing points at someone whose profile co-members can no longer read.
-- 7c: replace this function again and raise 'NON_ZERO_BALANCE' when the
-- caller's expense balance in the event is not zero, before the cleanup.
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

-- -------------------------------------------------------------- realtime
-- Deletes must be streamed too (deleted tasks).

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
