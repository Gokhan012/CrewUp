-- 0006_expenses.sql
-- Purpose: expenses, their shares and settlements with RLS and the
--          functions the app calls (add_expense, update_expense,
--          delete_expense, add_settlement, delete_settlement); replaces
--          leave_event so nobody leaves with an open balance.
-- Depends on: 0001_profiles.sql, 0002_events.sql, 0003_poll.sql,
--             0004_tasks.sql (leave_event), 0005_notifications.sql.
-- Run order: 6 (after 0005_notifications.sql). Re-runnable.
--
-- Rules mirror FakeExpenseRepository / ExpenseDraft (Dart checks the input
-- first; these functions are the second line of defense):
--   - amounts are kuruş; title 2-60 characters, note <= 200, amount up to
--     1.000.000 TL; payer and participants are members of the event;
--   - add: members whose rsvp is not "no" (the event owner always);
--   - edit / delete: the expense's creator, still a member;
--   - an equal split is computed here exactly like equalSplit in Dart;
--     custom shares must not be negative and must sum to the amount;
--   - settlements: recorded by one of the two parties, both members;
--     deleted by the recorder, still a member;
--   - leave_event refuses while the caller's balance is not zero.
--
-- Balances must always sum to zero, so the user columns have no cascade:
-- an account that appears in other people's expenses can't be deleted
-- until those expenses are gone.
--
-- Business failures are raised as exception messages with stable codes;
-- the Dart repository maps them to ExpenseFailure
-- (lib/features/expenses/data/supabase_expense_errors.dart):
--   NOT_AUTHENTICATED       no signed-in user
--   EVENT_NOT_FOUND         no event with this id
--   EXPENSE_NOT_FOUND       no expense with this id
--   SETTLEMENT_NOT_FOUND    no settlement with this id
--   NOT_MEMBER              the caller (or a party) is not a member
--   DECLINED_CANT_ADD       rsvp "no" members can't add expenses
--   NOT_CREATOR             edit / delete: the creator only
--   PARTIES_ONLY            a settlement is recorded by one of its parties
--   NOT_SETTLEMENT_CREATOR  only the recorder deletes a settlement
--   INVALID_SETTLEMENT      same person twice or amount not positive
--   INVALID_INPUT           any other value out of range
-- leave_event keeps the codes of 0002 and raises NON_ZERO_BALANCE.

-- ---------------------------------------------------------------- tables

create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events (id) on delete cascade,
  title text not null check (char_length(title) between 2 and 60),
  -- Kuruş, up to 1.000.000 TL.
  amount bigint not null check (amount between 1 and 100000000),
  payer_id uuid not null references public.profiles (id),
  split_type text not null check (split_type in ('equal', 'custom')),
  note text check (note is null or char_length(note) between 1 and 200),
  created_by uuid not null references public.profiles (id),
  created_at timestamptz not null default now()
);

create index if not exists expenses_event_id_idx on public.expenses (event_id);
create index if not exists expenses_payer_id_idx on public.expenses (payer_id);
create index if not exists expenses_created_by_idx on public.expenses (created_by);

create table if not exists public.expense_shares (
  expense_id uuid not null references public.expenses (id) on delete cascade,
  user_id uuid not null references public.profiles (id),
  amount bigint not null check (amount >= 0),
  primary key (expense_id, user_id)
);

create index if not exists expense_shares_user_id_idx on public.expense_shares (user_id);

create table if not exists public.settlements (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events (id) on delete cascade,
  from_user_id uuid not null references public.profiles (id),
  to_user_id uuid not null references public.profiles (id),
  amount bigint not null check (amount between 1 and 1000000000000),
  created_by uuid not null references public.profiles (id),
  created_at timestamptz not null default now(),
  constraint settlements_two_people check (from_user_id <> to_user_id)
);

create index if not exists settlements_event_id_idx on public.settlements (event_id);
create index if not exists settlements_from_user_id_idx on public.settlements (from_user_id);
create index if not exists settlements_to_user_id_idx on public.settlements (to_user_id);
create index if not exists settlements_created_by_idx on public.settlements (created_by);

alter table public.expenses enable row level security;
alter table public.expense_shares enable row level security;
alter table public.settlements enable row level security;

-- ---------------------------------------------------------------- grants

revoke all on public.expenses from anon, authenticated;
grant select on public.expenses to authenticated;
revoke all on public.expense_shares from anon, authenticated;
grant select on public.expense_shares to authenticated;
revoke all on public.settlements from anon, authenticated;
grant select on public.settlements to authenticated;

-- --------------------------------------------------------------- helpers

create or replace function public.can_see_expense(p_expense_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.expenses x
    join public.event_members m on m.event_id = x.event_id
    where x.id = p_expense_id and m.user_id = (select auth.uid())
  );
$$;

-- True when p_user_id appears in the expenses of one of my events, so the
-- names in the history stay readable after someone with a zero balance
-- has left.
create or replace function public.shares_expense_history_with(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.event_members mine
    join public.expenses x on x.event_id = mine.event_id
    left join public.expense_shares s on s.expense_id = x.id and s.user_id = p_user_id
    where mine.user_id = (select auth.uid())
      and (x.payer_id = p_user_id or x.created_by = p_user_id or s.user_id is not null)
  ) or exists (
    select 1
    from public.event_members mine
    join public.settlements t on t.event_id = mine.event_id
    where mine.user_id = (select auth.uid())
      and p_user_id in (t.from_user_id, t.to_user_id, t.created_by)
  );
$$;

-- Balance of one user in one event, like computeBalances in Dart.
-- Internal: used by leave_event.
create or replace function public.expense_balance(p_event_id uuid, p_user_id uuid)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select (
    coalesce((
      select sum(x.amount) from public.expenses x
      where x.event_id = p_event_id and x.payer_id = p_user_id
    ), 0)
    - coalesce((
      select sum(s.amount)
      from public.expense_shares s
      join public.expenses x on x.id = s.expense_id
      where x.event_id = p_event_id and s.user_id = p_user_id
    ), 0)
    + coalesce((
      select sum(t.amount) from public.settlements t
      where t.event_id = p_event_id and t.from_user_id = p_user_id
    ), 0)
    - coalesce((
      select sum(t.amount) from public.settlements t
      where t.event_id = p_event_id and t.to_user_id = p_user_id
    ), 0)
  )::bigint;
$$;

-- Checks an expense like ExpenseDraft.validate; raises INVALID_INPUT.
-- p_amounts (one per participant) is used by custom splits only.
-- Internal: used by add_expense and update_expense.
create or replace function public.expense_check_input(
  p_event_id uuid,
  p_title text,
  p_amount bigint,
  p_payer_id uuid,
  p_split_type text,
  p_participants uuid[],
  p_amounts bigint[],
  p_note text
)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_count int := coalesce(cardinality(p_participants), 0);
begin
  if p_title is null
     or char_length(btrim(p_title)) not between 2 and 60
     or p_amount is null
     or p_amount not between 1 and 100000000
     or p_split_type is null
     or p_split_type not in ('equal', 'custom')
     or char_length(coalesce(btrim(p_note), '')) > 200
     or v_count = 0 then
    raise exception 'INVALID_INPUT';
  end if;
  if not exists (
    select 1 from public.event_members m
    where m.event_id = p_event_id and m.user_id = p_payer_id
  ) then
    raise exception 'INVALID_INPUT';
  end if;
  -- Every participant is a member, and nobody is listed twice.
  if (
    select count(*) from public.event_members m
    where m.event_id = p_event_id and m.user_id = any (p_participants)
  ) <> v_count then
    raise exception 'INVALID_INPUT';
  end if;
  if p_split_type = 'custom' then
    if coalesce(cardinality(p_amounts), 0) <> v_count
       or exists (
         select 1 from unnest(p_amounts) as a (amount)
         where a.amount is null or a.amount not between 0 and 100000000
       )
       or (select sum(a.amount) from unnest(p_amounts) as a (amount)) <> p_amount then
      raise exception 'INVALID_INPUT';
    end if;
  end if;
end;
$$;

-- Replaces the shares of an expense. Internal.
create or replace function public.expense_set_shares(
  p_expense_id uuid,
  p_amount bigint,
  p_split_type text,
  p_participants uuid[],
  p_amounts bigint[]
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count int := cardinality(p_participants);
begin
  delete from public.expense_shares s where s.expense_id = p_expense_id;
  if p_split_type = 'custom' then
    insert into public.expense_shares (expense_id, user_id, amount)
    select p_expense_id, t.user_id, t.amount
    from unnest(p_participants, p_amounts) as t (user_id, amount);
  else
    -- The first (amount mod n) people, ordered by id, pay one kuruş more.
    insert into public.expense_shares (expense_id, user_id, amount)
    select
      p_expense_id,
      t.user_id,
      p_amount / v_count
        + case when row_number() over (order by t.user_id) <= p_amount % v_count then 1 else 0 end
    from unnest(p_participants) as t (user_id);
  end if;
end;
$$;

revoke execute on function public.can_see_expense(uuid) from public, anon;
grant execute on function public.can_see_expense(uuid) to authenticated;
revoke execute on function public.shares_expense_history_with(uuid) from public, anon;
grant execute on function public.shares_expense_history_with(uuid) to authenticated;
revoke execute on function public.expense_balance(uuid, uuid) from public, anon, authenticated;
revoke execute on function public.expense_check_input(uuid, text, bigint, uuid, text, uuid[], bigint[], text) from public, anon, authenticated;
revoke execute on function public.expense_set_shares(uuid, bigint, text, uuid[], bigint[]) from public, anon, authenticated;

-- -------------------------------------------------------------- policies

drop policy if exists expenses_select_member on public.expenses;
create policy expenses_select_member on public.expenses
  for select to authenticated
  using (public.is_event_member(event_id));

drop policy if exists expense_shares_select_member on public.expense_shares;
create policy expense_shares_select_member on public.expense_shares
  for select to authenticated
  using (public.can_see_expense(expense_id));

drop policy if exists settlements_select_member on public.settlements;
create policy settlements_select_member on public.settlements
  for select to authenticated
  using (public.is_event_member(event_id));

-- Added to the select policy of 0002 (policies are combined with "or").
drop policy if exists profiles_select_expense_history on public.profiles;
create policy profiles_select_expense_history on public.profiles
  for select to authenticated
  using (public.shares_expense_history_with(id));

-- ------------------------------------------------------------- functions
-- Each one locks the event row: adding or changing money and leaving the
-- event can't overlap.

create or replace function public.add_expense(
  p_event_id uuid,
  p_title text,
  p_amount bigint,
  p_payer_id uuid,
  p_split_type text,
  p_participants uuid[],
  p_amounts bigint[] default null,
  p_note text default null
)
returns public.expenses
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_member public.event_members;
  v_expense public.expenses;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  perform 1 from public.events e where e.id = p_event_id for update;
  if not found then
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
  perform public.expense_check_input(
    p_event_id, p_title, p_amount, p_payer_id, p_split_type, p_participants, p_amounts, p_note
  );
  insert into public.expenses (
    event_id, title, amount, payer_id, split_type, note, created_by
  )
  values (
    p_event_id, btrim(p_title), p_amount, p_payer_id, p_split_type,
    nullif(btrim(p_note), ''), v_uid
  )
  returning * into v_expense;
  perform public.expense_set_shares(
    v_expense.id, p_amount, p_split_type, p_participants, p_amounts
  );
  perform public.notify_members(
    'expenseAdded', p_event_id, v_uid, p_participants,
    jsonb_build_object('amount', p_amount, 'expenseTitle', v_expense.title)
  );
  return v_expense;
end;
$$;

create or replace function public.update_expense(
  p_expense_id uuid,
  p_title text,
  p_amount bigint,
  p_payer_id uuid,
  p_split_type text,
  p_participants uuid[],
  p_amounts bigint[] default null,
  p_note text default null
)
returns public.expenses
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_expense public.expenses;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  perform 1 from public.events e
  where e.id = (select x.event_id from public.expenses x where x.id = p_expense_id)
  for update;
  select * into v_expense from public.expenses x where x.id = p_expense_id for update;
  if not found then
    raise exception 'EXPENSE_NOT_FOUND';
  end if;
  if not exists (
    select 1 from public.event_members m
    where m.event_id = v_expense.event_id and m.user_id = v_uid
  ) then
    raise exception 'NOT_MEMBER';
  end if;
  if v_expense.created_by <> v_uid then
    raise exception 'NOT_CREATOR';
  end if;
  perform public.expense_check_input(
    v_expense.event_id, p_title, p_amount, p_payer_id, p_split_type,
    p_participants, p_amounts, p_note
  );
  -- Written even when only the shares change, so realtime streams it.
  update public.expenses x
  set title = btrim(p_title),
      amount = p_amount,
      payer_id = p_payer_id,
      split_type = p_split_type,
      note = nullif(btrim(p_note), '')
  where x.id = p_expense_id
  returning * into v_expense;
  perform public.expense_set_shares(
    v_expense.id, p_amount, p_split_type, p_participants, p_amounts
  );
  return v_expense;
end;
$$;

create or replace function public.delete_expense(p_expense_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_expense public.expenses;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  perform 1 from public.events e
  where e.id = (select x.event_id from public.expenses x where x.id = p_expense_id)
  for update;
  select * into v_expense from public.expenses x where x.id = p_expense_id for update;
  if not found then
    raise exception 'EXPENSE_NOT_FOUND';
  end if;
  if not exists (
    select 1 from public.event_members m
    where m.event_id = v_expense.event_id and m.user_id = v_uid
  ) then
    raise exception 'NOT_MEMBER';
  end if;
  if v_expense.created_by <> v_uid then
    raise exception 'NOT_CREATOR';
  end if;
  delete from public.expenses x where x.id = p_expense_id;
end;
$$;

create or replace function public.add_settlement(
  p_event_id uuid,
  p_from_user_id uuid,
  p_to_user_id uuid,
  p_amount bigint
)
returns public.settlements
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_settlement public.settlements;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  perform 1 from public.events e where e.id = p_event_id for update;
  if not found then
    raise exception 'EVENT_NOT_FOUND';
  end if;
  if v_uid is distinct from p_from_user_id and v_uid is distinct from p_to_user_id then
    raise exception 'PARTIES_ONLY';
  end if;
  if not exists (
    select 1 from public.event_members m
    where m.event_id = p_event_id and m.user_id = p_from_user_id
  ) or not exists (
    select 1 from public.event_members m
    where m.event_id = p_event_id and m.user_id = p_to_user_id
  ) then
    raise exception 'NOT_MEMBER';
  end if;
  if p_from_user_id = p_to_user_id
     or p_amount is null
     or p_amount not between 1 and 1000000000000 then
    raise exception 'INVALID_SETTLEMENT';
  end if;
  insert into public.settlements (event_id, from_user_id, to_user_id, amount, created_by)
  values (p_event_id, p_from_user_id, p_to_user_id, p_amount, v_uid)
  returning * into v_settlement;
  perform public.notify_members(
    'settlementRecorded', p_event_id, v_uid, array[p_from_user_id, p_to_user_id],
    jsonb_build_object(
      'amount', p_amount, 'fromUserId', p_from_user_id, 'toUserId', p_to_user_id
    )
  );
  return v_settlement;
end;
$$;

create or replace function public.delete_settlement(p_settlement_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_settlement public.settlements;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  perform 1 from public.events e
  where e.id = (select t.event_id from public.settlements t where t.id = p_settlement_id)
  for update;
  select * into v_settlement
  from public.settlements t where t.id = p_settlement_id for update;
  if not found then
    raise exception 'SETTLEMENT_NOT_FOUND';
  end if;
  if not exists (
    select 1 from public.event_members m
    where m.event_id = v_settlement.event_id and m.user_id = v_uid
  ) then
    raise exception 'NOT_MEMBER';
  end if;
  if v_settlement.created_by <> v_uid then
    raise exception 'NOT_SETTLEMENT_CREATOR';
  end if;
  delete from public.settlements t where t.id = p_settlement_id;
end;
$$;

revoke execute on function public.add_expense(uuid, text, bigint, uuid, text, uuid[], bigint[], text) from public, anon;
grant execute on function public.add_expense(uuid, text, bigint, uuid, text, uuid[], bigint[], text) to authenticated;
revoke execute on function public.update_expense(uuid, text, bigint, uuid, text, uuid[], bigint[], text) from public, anon;
grant execute on function public.update_expense(uuid, text, bigint, uuid, text, uuid[], bigint[], text) to authenticated;
revoke execute on function public.delete_expense(uuid) from public, anon;
grant execute on function public.delete_expense(uuid) to authenticated;
revoke execute on function public.add_settlement(uuid, uuid, uuid, bigint) from public, anon;
grant execute on function public.add_settlement(uuid, uuid, uuid, bigint) to authenticated;
revoke execute on function public.delete_settlement(uuid) from public, anon;
grant execute on function public.delete_settlement(uuid) to authenticated;

-- ---------------------------------------------------------- leave_event
-- Replaces the 0004 version: same checks, codes, cleanup and grants, plus
-- the balance check.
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
  perform 1 from public.events e where e.id = p_event_id for update;
  select m.role into v_role
  from public.event_members m
  where m.event_id = p_event_id and m.user_id = v_uid;
  if not found then
    raise exception 'NOT_MEMBER';
  end if;
  if v_role = 'owner' then
    raise exception 'OWNER_CANNOT_LEAVE';
  end if;
  if public.expense_balance(p_event_id, v_uid) <> 0 then
    raise exception 'NON_ZERO_BALANCE';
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
-- Shares change only together with their expense, so they aren't streamed.

alter table public.expenses replica identity full;
alter table public.settlements replica identity full;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'expenses'
  ) then
    alter publication supabase_realtime add table public.expenses;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'settlements'
  ) then
    alter publication supabase_realtime add table public.settlements;
  end if;
end;
$$;
