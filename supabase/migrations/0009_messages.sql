-- 0009_messages.sql
-- Purpose: one-to-one messages between friends with RLS and the functions
--          the app calls (open_conversation, send_message,
--          mark_conversation_read, my_conversations).
-- Depends on: 0001_profiles.sql, 0008_friends.sql.
-- Run order: 9 (after 0008_friends.sql). Re-runnable.
--
-- Rules mirror FakeMessageRepository / MessageRules: only friends write to
-- each other (1-1000 characters); a conversation stays readable after the
-- friendship ends. The conversation id is the one Conversation.idFor makes
-- in Dart: conv-<smaller user id>-<larger user id>.
--
-- Codes (lib/features/messages/data/supabase_message_errors.dart):
--   NOT_AUTHENTICATED       no signed-in user
--   CONVERSATION_NOT_FOUND  no such conversation of the caller
--   CANNOT_MESSAGE          the two are not friends, or one blocked the other
--   MESSAGE_EMPTY           nothing but spaces
--   MESSAGE_TOO_LONG        more than 1000 characters

-- ---------------------------------------------------------------- tables

create table if not exists public.conversations (
  id text primary key,
  user_a uuid not null references public.profiles (id) on delete cascade,
  user_b uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint conversations_ordered check (user_a < user_b),
  constraint conversations_id_shape check (id = 'conv-' || user_a::text || '-' || user_b::text)
);

create index if not exists conversations_user_a_idx on public.conversations (user_a);
create index if not exists conversations_user_b_idx on public.conversations (user_b);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  -- The order of sending, also within the same instant.
  seq bigint generated always as identity,
  conversation_id text not null references public.conversations (id) on delete cascade,
  sender_id uuid not null references public.profiles (id) on delete cascade,
  recipient_id uuid not null references public.profiles (id) on delete cascade,
  body text not null check (char_length(body) between 1 and 1000),
  sent_at timestamptz not null default now(),
  read_at timestamptz
);

create index if not exists messages_conversation_idx on public.messages (conversation_id, seq desc);
create index if not exists messages_sender_id_idx on public.messages (sender_id);
create index if not exists messages_recipient_id_idx on public.messages (recipient_id);
create index if not exists messages_unread_idx
  on public.messages (recipient_id) where read_at is null;

alter table public.conversations enable row level security;
alter table public.messages enable row level security;

-- ------------------------------------------------------ grants, policies

revoke all on public.conversations from anon, authenticated;
grant select on public.conversations to authenticated;
revoke all on public.messages from anon, authenticated;
grant select on public.messages to authenticated;

drop policy if exists conversations_select_own on public.conversations;
create policy conversations_select_own on public.conversations
  for select to authenticated
  using ((select auth.uid()) in (user_a, user_b));

drop policy if exists messages_select_own on public.messages;
create policy messages_select_own on public.messages
  for select to authenticated
  using ((select auth.uid()) in (sender_id, recipient_id));

-- --------------------------------------------------------------- helpers

create or replace function public.has_conversation_with(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.conversations c
    where c.user_a = least((select auth.uid()), p_user_id)
      and c.user_b = greatest((select auth.uid()), p_user_id)
  );
$$;

revoke execute on function public.has_conversation_with(uuid) from public, anon;
grant execute on function public.has_conversation_with(uuid) to authenticated;

-- The name stays in the chat after the friendship ends. Added to the
-- select policies of 0002, 0006, 0007 and 0008.
drop policy if exists profiles_select_conversation on public.profiles;
create policy profiles_select_conversation on public.profiles
  for select to authenticated
  using (public.has_conversation_with(id));

-- ------------------------------------------------------------- functions

create or replace function public.open_conversation(p_other uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_a uuid := least(v_uid, p_other);
  v_b uuid := greatest(v_uid, p_other);
  v_id text := 'conv-' || v_a::text || '-' || v_b::text;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if p_other is null
     or not public.are_friends(v_uid, p_other)
     or public.is_blocked_between(v_uid, p_other) then
    raise exception 'CANNOT_MESSAGE';
  end if;
  insert into public.conversations (id, user_a, user_b)
  values (v_id, v_a, v_b)
  on conflict (id) do nothing;
  return v_id;
end;
$$;

create or replace function public.send_message(p_conversation_id text, p_body text)
returns public.messages
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_conversation public.conversations;
  v_other uuid;
  v_body text := btrim(coalesce(p_body, ''), E' \t\r\n');
  v_message public.messages;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select * into v_conversation
  from public.conversations c
  where c.id = p_conversation_id and v_uid in (c.user_a, c.user_b);
  if not found then
    raise exception 'CONVERSATION_NOT_FOUND';
  end if;
  v_other := case
    when v_conversation.user_a = v_uid then v_conversation.user_b
    else v_conversation.user_a
  end;
  if not public.are_friends(v_uid, v_other) or public.is_blocked_between(v_uid, v_other) then
    raise exception 'CANNOT_MESSAGE';
  end if;
  if v_body = '' then
    raise exception 'MESSAGE_EMPTY';
  end if;
  if char_length(v_body) > 1000 then
    raise exception 'MESSAGE_TOO_LONG';
  end if;
  insert into public.messages (conversation_id, sender_id, recipient_id, body)
  values (p_conversation_id, v_uid, v_other, v_body)
  returning * into v_message;
  return v_message;
end;
$$;

create or replace function public.mark_conversation_read(p_conversation_id text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if not exists (
    select 1 from public.conversations c
    where c.id = p_conversation_id and v_uid in (c.user_a, c.user_b)
  ) then
    raise exception 'CONVERSATION_NOT_FOUND';
  end if;
  update public.messages m
  set read_at = now()
  where m.conversation_id = p_conversation_id
    and m.recipient_id = v_uid
    and m.read_at is null;
end;
$$;

-- The caller's conversations that have messages, newest first.
create or replace function public.my_conversations()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  return coalesce((
    select jsonb_agg(
      jsonb_build_object(
        'conversation_id', c.id,
        'other', public.profile_json(case when c.user_a = v_uid then c.user_b else c.user_a end),
        'last_message', to_jsonb(l),
        'unread', (
          select count(*) from public.messages u
          where u.conversation_id = c.id and u.recipient_id = v_uid and u.read_at is null
        )
      )
      order by l.seq desc
    )
    from public.conversations c
    cross join lateral (
      select m.* from public.messages m
      where m.conversation_id = c.id
      order by m.seq desc
      limit 1
    ) l
    where v_uid in (c.user_a, c.user_b)
  ), '[]'::jsonb);
end;
$$;

revoke execute on function public.open_conversation(uuid) from public, anon;
grant execute on function public.open_conversation(uuid) to authenticated;
revoke execute on function public.send_message(text, text) from public, anon;
grant execute on function public.send_message(text, text) to authenticated;
revoke execute on function public.mark_conversation_read(text) from public, anon;
grant execute on function public.mark_conversation_read(text) to authenticated;
revoke execute on function public.my_conversations() from public, anon;
grant execute on function public.my_conversations() to authenticated;

-- -------------------------------------------------------------- realtime

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'messages'
  ) then
    alter publication supabase_realtime add table public.messages;
  end if;
end;
$$;
