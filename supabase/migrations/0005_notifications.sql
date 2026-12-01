-- 0005_notifications.sql
-- Purpose: in-app notifications with RLS, the notify_members helper and
--          the triggers on event_members, events and tasks. Expenses (0006)
--          and photos (0007) call notify_members from their functions.
-- Depends on: 0001_profiles.sql, 0002_events.sql, 0004_tasks.sql.
-- Run order: 5 (after 0004_tasks.sql). Re-runnable.
--
-- Rules mirror NotificationRecipients and the notify calls of the fakes:
--   - only current members of the event receive, never the actor;
--   - memberJoined / rsvpChanged: the owner; timeChosen / timeCleared /
--     eventFinished: everyone but the owner; taskClaimed: the owner and
--     the task's creator;
--   - members added by an invitation (0008) don't raise memberJoined;
--   - leaving an event removes the leaver's notifications of that event.
--
-- Clients never insert. They read, mark read and delete their own rows
-- directly; a row that isn't theirs simply isn't there.

-- ---------------------------------------------------------------- tables

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.profiles (id) on delete cascade,
  event_id uuid not null references public.events (id) on delete cascade,
  -- Exactly the Dart NotificationType names.
  type text not null check (
    type in (
      'memberJoined', 'rsvpChanged', 'timeChosen', 'timeCleared', 'taskClaimed',
      'expenseAdded', 'settlementRecorded', 'eventFinished', 'photosAdded'
    )
  ),
  actor_id uuid references public.profiles (id) on delete set null,
  params jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create index if not exists notifications_recipient_idx
  on public.notifications (recipient_id, created_at desc);
create index if not exists notifications_event_id_idx on public.notifications (event_id);
create index if not exists notifications_actor_id_idx on public.notifications (actor_id);

alter table public.notifications enable row level security;

-- ---------------------------------------------------------------- grants

revoke all on public.notifications from anon, authenticated;
grant select, delete on public.notifications to authenticated;
grant update (read_at) on public.notifications to authenticated;

-- -------------------------------------------------------------- policies

drop policy if exists notifications_select_own on public.notifications;
create policy notifications_select_own on public.notifications
  for select to authenticated
  using (recipient_id = (select auth.uid()));

drop policy if exists notifications_update_own on public.notifications;
create policy notifications_update_own on public.notifications
  for update to authenticated
  using (recipient_id = (select auth.uid()))
  with check (recipient_id = (select auth.uid()));

drop policy if exists notifications_delete_own on public.notifications;
create policy notifications_delete_own on public.notifications
  for delete to authenticated
  using (recipient_id = (select auth.uid()));

-- --------------------------------------------------------------- helpers

-- One row per candidate who is a member of the event and not the actor.
-- Internal: called by triggers and by the functions of later migrations.
create or replace function public.notify_members(
  p_type text,
  p_event_id uuid,
  p_actor_id uuid,
  p_candidates uuid[],
  p_params jsonb
)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.notifications (recipient_id, event_id, type, actor_id, params)
  select m.user_id, p_event_id, p_type, p_actor_id, coalesce(p_params, '{}'::jsonb)
  from public.event_members m
  where m.event_id = p_event_id
    and m.user_id = any (p_candidates)
    and m.user_id is distinct from p_actor_id;
$$;

revoke execute on function public.notify_members(text, uuid, uuid, uuid[], jsonb) from public, anon, authenticated;

-- -------------------------------------------------------------- triggers

create or replace function public.event_members_notify()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_owner_id uuid;
begin
  if tg_op = 'DELETE' then
    delete from public.notifications n
    where n.event_id = old.event_id and n.recipient_id = old.user_id;
    return null;
  end if;
  if new.user_id is distinct from v_uid then
    return null;
  end if;
  select e.owner_id into v_owner_id from public.events e where e.id = new.event_id;
  if tg_op = 'INSERT' then
    if new.role = 'member' then
      perform public.notify_members(
        'memberJoined', new.event_id, new.user_id, array[v_owner_id], '{}'::jsonb
      );
    end if;
  elsif new.rsvp is distinct from old.rsvp then
    perform public.notify_members(
      'rsvpChanged', new.event_id, new.user_id, array[v_owner_id],
      jsonb_build_object('rsvp', new.rsvp)
    );
  end if;
  return null;
end;
$$;

revoke execute on function public.event_members_notify() from public, anon, authenticated;

drop trigger if exists event_members_notify on public.event_members;
create trigger event_members_notify
  after insert or update or delete on public.event_members
  for each row execute function public.event_members_notify();

create or replace function public.events_notify()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_others uuid[];
begin
  if new.chosen_option_id is not distinct from old.chosen_option_id
     and new.finished_at is not distinct from old.finished_at then
    return null;
  end if;
  select array_agg(m.user_id) into v_others
  from public.event_members m
  where m.event_id = new.id and m.role <> 'owner';
  if new.chosen_option_id is distinct from old.chosen_option_id then
    if new.chosen_option_id is null then
      perform public.notify_members(
        'timeCleared', new.id, new.owner_id, v_others, '{}'::jsonb
      );
    else
      perform public.notify_members(
        'timeChosen', new.id, new.owner_id, v_others,
        jsonb_build_object(
          'time',
          to_char(new.chosen_time at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
        )
      );
    end if;
  end if;
  if old.finished_at is null and new.finished_at is not null then
    perform public.notify_members(
      'eventFinished', new.id, new.owner_id, v_others, '{}'::jsonb
    );
  end if;
  return null;
end;
$$;

revoke execute on function public.events_notify() from public, anon, authenticated;

drop trigger if exists events_notify on public.events;
create trigger events_notify
  after update on public.events
  for each row execute function public.events_notify();

create or replace function public.tasks_notify()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid;
begin
  if old.assignee_id is null and new.assignee_id is not null then
    select e.owner_id into v_owner_id from public.events e where e.id = new.event_id;
    perform public.notify_members(
      'taskClaimed', new.event_id, new.assignee_id,
      array[v_owner_id, new.created_by],
      jsonb_build_object('taskTitle', new.title)
    );
  end if;
  return null;
end;
$$;

revoke execute on function public.tasks_notify() from public, anon, authenticated;

drop trigger if exists tasks_notify on public.tasks;
create trigger tasks_notify
  after update on public.tasks
  for each row execute function public.tasks_notify();

-- -------------------------------------------------------------- realtime

alter table public.notifications replica identity full;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'notifications'
  ) then
    alter publication supabase_realtime add table public.notifications;
  end if;
end;
$$;
