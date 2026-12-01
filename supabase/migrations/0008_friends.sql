-- 0008_friends.sql
-- Purpose: friendships, blocks, favorites, friend groups, hidden
--          suggestions, friend codes, user search and event invitations.
-- Depends on: 0001_profiles.sql, 0002_events.sql, 0005_notifications.sql.
-- Run order: 8 (after 0007_photos.sql). Re-runnable.
--
-- Rules mirror FriendGraph and FakeFriendRepository. Sorting by Turkish
-- names, first names and the code's shape are handled in Dart.
--
-- No client reads these tables: friends_overview returns the caller's own
-- picture, and search_users the name and photo of matching people only.
-- Every change also touches social_pulse for the people it concerns; that
-- is the one streamed table, so a deleted friendship or block never
-- reaches anyone else.
--
-- Codes (lib/features/friends/data/supabase_friend_errors.dart):
--   NOT_AUTHENTICATED       no signed-in user
--   SELF                    a request to / a block of oneself
--   USER_NOT_FOUND          no such user
--   FRIENDSHIP_EXISTS       a request is pending or they are friends
--   REQUEST_NOT_FOUND       no pending request between the two
--   NOT_ADDRESSEE           the other side must answer / withdraw it
--   NOT_FRIENDS             the two are not friends
--   FRIEND_BLOCKED          one of the two blocked the other
--   NOT_BLOCKED             the caller didn't block this person
--   NOT_EVENT_OWNER         only the owner invites
--   EVENT_FINISHED          the event is over
--   ALREADY_EVENT_MEMBER    already in the event
--   GROUP_NAME_INVALID      group name 1-30 characters
--   TOO_MANY_GROUPS         at most 10 groups
--   TOO_MANY_GROUP_MEMBERS  at most 20 people in a group
--   GROUP_MEMBER_NOT_FRIEND only friends go into groups
--   GROUP_NOT_FOUND         no such group of the caller
--   INVALID_FRIEND_CODE     the code is malformed
--   FRIEND_CODE_NOT_FOUND   nobody has this code
--   OWN_FRIEND_CODE         the caller's own code
--   ALREADY_FRIENDS         the code belongs to a friend

-- ---------------------------------------------------------------- tables

create table if not exists public.friendships (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles (id) on delete cascade,
  addressee_id uuid not null references public.profiles (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  responded_at timestamptz,
  constraint friendships_two_people check (requester_id <> addressee_id)
);

-- One row per pair, whoever asked.
create unique index if not exists friendships_pair_key
  on public.friendships (least(requester_id, addressee_id), greatest(requester_id, addressee_id));
create index if not exists friendships_requester_id_idx on public.friendships (requester_id);
create index if not exists friendships_addressee_id_idx on public.friendships (addressee_id);

create table if not exists public.user_blocks (
  blocker_id uuid not null references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  constraint user_blocks_two_people check (blocker_id <> blocked_id)
);

create index if not exists user_blocks_blocked_id_idx on public.user_blocks (blocked_id);

create table if not exists public.friend_favorites (
  user_id uuid not null references public.profiles (id) on delete cascade,
  friend_id uuid not null references public.profiles (id) on delete cascade,
  primary key (user_id, friend_id)
);

create index if not exists friend_favorites_friend_id_idx on public.friend_favorites (friend_id);

create table if not exists public.friend_groups (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 30),
  created_at timestamptz not null default now()
);

create index if not exists friend_groups_owner_id_idx on public.friend_groups (owner_id);

create table if not exists public.friend_group_members (
  group_id uuid not null references public.friend_groups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  position int not null,
  primary key (group_id, user_id)
);

create index if not exists friend_group_members_user_id_idx on public.friend_group_members (user_id);

create table if not exists public.hidden_suggestions (
  user_id uuid not null references public.profiles (id) on delete cascade,
  other_id uuid not null references public.profiles (id) on delete cascade,
  primary key (user_id, other_id)
);

create index if not exists hidden_suggestions_other_id_idx on public.hidden_suggestions (other_id);

-- Random, unlike the fake's code: it can't be computed from a user id.
create table if not exists public.friend_codes (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  code text not null unique check (code ~ '^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{8}$')
);

-- Changes whenever the caller's friends_overview may have changed.
create table if not exists public.social_pulse (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  changed_at timestamptz not null default now()
);

alter table public.friendships enable row level security;
alter table public.user_blocks enable row level security;
alter table public.friend_favorites enable row level security;
alter table public.friend_groups enable row level security;
alter table public.friend_group_members enable row level security;
alter table public.hidden_suggestions enable row level security;
alter table public.friend_codes enable row level security;
alter table public.social_pulse enable row level security;

-- ------------------------------------------------------ grants, policies

revoke all on public.friendships from anon, authenticated;
revoke all on public.user_blocks from anon, authenticated;
revoke all on public.friend_favorites from anon, authenticated;
revoke all on public.friend_groups from anon, authenticated;
revoke all on public.friend_group_members from anon, authenticated;
revoke all on public.hidden_suggestions from anon, authenticated;
revoke all on public.friend_codes from anon, authenticated;
revoke all on public.social_pulse from anon, authenticated;
grant select on public.social_pulse to authenticated;

drop policy if exists social_pulse_select_own on public.social_pulse;
create policy social_pulse_select_own on public.social_pulse
  for select to authenticated
  using (user_id = (select auth.uid()));

-- --------------------------------------------------------------- helpers

create or replace function public.are_friends(p_a uuid, p_b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and ((f.requester_id = p_a and f.addressee_id = p_b)
        or (f.requester_id = p_b and f.addressee_id = p_a))
  );
$$;

create or replace function public.is_blocked_between(p_a uuid, p_b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.user_blocks b
    where (b.blocker_id = p_a and b.blocked_id = p_b)
       or (b.blocker_id = p_b and b.blocked_id = p_a)
  );
$$;

create or replace function public.friend_ids(p_user_id uuid)
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select case when f.requester_id = p_user_id then f.addressee_id else f.requester_id end
  from public.friendships f
  where f.status = 'accepted' and p_user_id in (f.requester_id, f.addressee_id);
$$;

-- Friends and people with a pending request can read each other's profile.
create or replace function public.is_linked_with(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.friendships f
    where (f.requester_id = (select auth.uid()) and f.addressee_id = p_user_id)
       or (f.requester_id = p_user_id and f.addressee_id = (select auth.uid()))
  );
$$;

create or replace function public.profile_json(p_user_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', p.id, 'full_name', p.full_name, 'avatar_url', p.avatar_url)
  from public.profiles p
  where p.id = p_user_id;
$$;

-- Like turkishLowerCase in Dart, whatever the database's locale is.
create or replace function public.turkish_lower(p_text text)
returns text
language sql
immutable
set search_path = ''
as $$
  select lower(translate(p_text, 'Iİ' || 'ÇĞÖŞÜ', 'ıi' || 'çğöşü'));
$$;

create or replace function public.touch_social(p_user_ids uuid[])
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.social_pulse (user_id, changed_at)
  select p.id, clock_timestamp()
  from public.profiles p
  where p.id = any (p_user_ids)
  order by p.id
  on conflict (user_id) do update set changed_at = excluded.changed_at;
$$;

-- What ends with a friendship: favorites and group places, both ways.
create or replace function public.unlink_friends(p_a uuid, p_b uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.friend_favorites v
  where (v.user_id = p_a and v.friend_id = p_b) or (v.user_id = p_b and v.friend_id = p_a);
  delete from public.friend_group_members gm
  using public.friend_groups g
  where g.id = gm.group_id
    and ((g.owner_id = p_a and gm.user_id = p_b) or (g.owner_id = p_b and gm.user_id = p_a));
$$;

revoke execute on function public.are_friends(uuid, uuid) from public, anon, authenticated;
revoke execute on function public.is_blocked_between(uuid, uuid) from public, anon, authenticated;
revoke execute on function public.friend_ids(uuid) from public, anon, authenticated;
revoke execute on function public.is_linked_with(uuid) from public, anon;
grant execute on function public.is_linked_with(uuid) to authenticated;
revoke execute on function public.profile_json(uuid) from public, anon, authenticated;
revoke execute on function public.turkish_lower(text) from public, anon, authenticated;
revoke execute on function public.touch_social(uuid[]) from public, anon, authenticated;
revoke execute on function public.unlink_friends(uuid, uuid) from public, anon, authenticated;

-- Added to the select policies of 0002, 0006 and 0007.
drop policy if exists profiles_select_linked on public.profiles;
create policy profiles_select_linked on public.profiles
  for select to authenticated
  using (public.is_linked_with(id));

-- --------------------------------------------------------------- reading

-- Everything the friends screen shows, as one object. Lists are unsorted
-- (Dart sorts by Turkish names), suggestions are the best 50.
create or replace function public.friends_overview()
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
  return (
    with
    my_friends as materialized (
      select f.id from public.friend_ids(v_uid) as f (id)
    ),
    shared as materialized (
      select theirs.user_id, e.id as event_id, e.title,
             coalesce(e.chosen_time, e.created_at) as at
      from public.event_members mine
      join public.event_members theirs
        on theirs.event_id = mine.event_id and theirs.user_id <> v_uid
      join public.events e on e.id = mine.event_id
      where mine.user_id = v_uid
    ),
    shared_by_user as materialized (
      select s.user_id,
             jsonb_agg(s.event_id order by s.at) as event_ids,
             count(*)::int as event_count,
             (array_agg(s.title order by s.at desc))[1] as last_title
      from shared s
      group by s.user_id
    ),
    -- (person, friend of mine) pairs: that person's mutual friends.
    mutual as materialized (
      select case when f.requester_id = mf.id then f.addressee_id else f.requester_id end as person_id,
             mf.id as friend_id
      from my_friends mf
      join public.friendships f
        on f.status = 'accepted' and mf.id in (f.requester_id, f.addressee_id)
    ),
    mutual_by_person as materialized (
      select m.person_id,
             count(*)::int as mutual_count,
             jsonb_agg(public.profile_json(m.friend_id)) as profiles
      from mutual m
      where m.person_id <> v_uid
      group by m.person_id
    ),
    pending as materialized (
      select f.requester_id, f.addressee_id, f.created_at
      from public.friendships f
      where f.status = 'pending' and v_uid in (f.requester_id, f.addressee_id)
    ),
    candidates as materialized (
      select person_id as id from mutual_by_person
      union
      select user_id from shared_by_user
      union
      select addressee_id from pending where requester_id = v_uid
    ),
    suggestions as materialized (
      select c.id,
             coalesce(mb.mutual_count, 0) as mutual_count,
             coalesce(mb.profiles, '[]'::jsonb) as mutual_profiles,
             coalesce(sb.event_count, 0) as event_count,
             sb.last_title,
             exists (
               select 1 from pending o where o.requester_id = v_uid and o.addressee_id = c.id
             ) as requested
      from candidates c
      left join mutual_by_person mb on mb.person_id = c.id
      left join shared_by_user sb on sb.user_id = c.id
      where c.id <> v_uid
        and not exists (select 1 from my_friends mf where mf.id = c.id)
        and not exists (
          select 1 from public.hidden_suggestions h
          where h.user_id = v_uid and h.other_id = c.id
        )
        and not exists (
          select 1 from pending i where i.requester_id = c.id and i.addressee_id = v_uid
        )
        and not public.is_blocked_between(v_uid, c.id)
      order by mutual_count desc, event_count desc, c.id
      limit 50
    )
    select jsonb_build_object(
      'friends', coalesce((
        select jsonb_agg(jsonb_build_object(
          'profile', public.profile_json(mf.id),
          'favorite', exists (
            select 1 from public.friend_favorites v
            where v.user_id = v_uid and v.friend_id = mf.id
          ),
          'shared_event_ids', coalesce(sb.event_ids, '[]'::jsonb),
          'last_shared_event_title', sb.last_title,
          'mutual_friends', coalesce(mb.profiles, '[]'::jsonb)
        ))
        from my_friends mf
        left join shared_by_user sb on sb.user_id = mf.id
        left join mutual_by_person mb on mb.person_id = mf.id
      ), '[]'::jsonb),
      'incoming', coalesce((
        select jsonb_agg(jsonb_build_object(
          'profile', public.profile_json(p.requester_id), 'sent_at', p.created_at
        ))
        from pending p where p.addressee_id = v_uid
      ), '[]'::jsonb),
      'outgoing', coalesce((
        select jsonb_agg(jsonb_build_object(
          'profile', public.profile_json(p.addressee_id), 'sent_at', p.created_at
        ))
        from pending p where p.requester_id = v_uid
      ), '[]'::jsonb),
      'suggestions', coalesce((
        select jsonb_agg(jsonb_build_object(
          'profile', public.profile_json(s.id),
          'mutual_friends', s.mutual_profiles,
          'shared_events', s.event_count,
          'shared_event_title', s.last_title,
          'requested', s.requested
        ))
        from suggestions s
      ), '[]'::jsonb),
      'groups', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', g.id,
          'owner_id', g.owner_id,
          'name', g.name,
          'member_ids', coalesce((
            select jsonb_agg(gm.user_id order by gm.position)
            from public.friend_group_members gm where gm.group_id = g.id
          ), '[]'::jsonb)
        ))
        from public.friend_groups g where g.owner_id = v_uid
      ), '[]'::jsonb),
      'blocked', coalesce((
        select jsonb_agg(jsonb_build_object(
          'profile', public.profile_json(b.blocked_id), 'since', b.created_at
        ))
        from public.user_blocks b where b.blocker_id = v_uid
      ), '[]'::jsonb),
      'hidden_suggestions', (
        select count(*) from public.hidden_suggestions h where h.user_id = v_uid
      )
    )
  );
end;
$$;

-- People whose name contains the text (2+ characters): name and photo, the
-- number of mutual friends and the relation. At most 30.
create or replace function public.search_users(p_query text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_query text := public.turkish_lower(btrim(coalesce(p_query, '')));
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if char_length(v_query) < 2 then
    return '[]'::jsonb;
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'profile', public.profile_json(p.id),
      'mutual_friends', (
        select count(*)
        from public.friend_ids(v_uid) as a (id)
        join public.friend_ids(p.id) as b (id) on b.id = a.id
      ),
      'relation', coalesce((
        select case
          when f.status = 'accepted' then 'friend'
          when f.requester_id = v_uid then 'outgoing'
          else 'incoming'
        end
        from public.friendships f
        where (f.requester_id = v_uid and f.addressee_id = p.id)
           or (f.requester_id = p.id and f.addressee_id = v_uid)
      ), 'none')
    ))
    from (
      select q.id
      from public.profiles q
      where q.id <> v_uid
        and strpos(public.turkish_lower(q.full_name), v_query) > 0
        and not public.is_blocked_between(v_uid, q.id)
      order by public.turkish_lower(q.full_name), q.id
      limit 30
    ) p
  ), '[]'::jsonb);
end;
$$;

-- The caller's own code, created on first use.
create or replace function public.my_friend_code()
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  v_uid uuid := (select auth.uid());
  v_code text;
  b int;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  loop
    select c.code into v_code from public.friend_codes c where c.user_id = v_uid;
    if found then
      return v_code;
    end if;
    v_code := '';
    while char_length(v_code) < 8 loop
      b := get_byte(extensions.gen_random_bytes(1), 0);
      -- 248 = 8 * 31, see generate_invite_code.
      if b < 248 then
        v_code := v_code || substr(alphabet, (b % 31) + 1, 1);
      end if;
    end loop;
    -- A taken code or a parallel call: nothing is inserted, look again.
    insert into public.friend_codes (user_id, code)
    values (v_uid, v_code)
    on conflict do nothing;
  end loop;
end;
$$;

-- -------------------------------------------------------------- requests

create or replace function public.send_friend_request(p_to uuid)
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
  if not exists (select 1 from public.profiles p where p.id = p_to) then
    raise exception 'USER_NOT_FOUND';
  end if;
  if p_to = v_uid then
    raise exception 'SELF';
  end if;
  if public.is_blocked_between(v_uid, p_to) then
    raise exception 'FRIEND_BLOCKED';
  end if;
  begin
    insert into public.friendships (requester_id, addressee_id) values (v_uid, p_to);
  exception when unique_violation then
    raise exception 'FRIENDSHIP_EXISTS';
  end;
  perform public.touch_social(array[v_uid, p_to]);
end;
$$;

create or replace function public.send_friend_request_by_code(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_code text := upper(regexp_replace(coalesce(p_code, ''), '[\s-]', '', 'g'));
  v_owner_id uuid;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if v_code !~ '^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{8}$' then
    raise exception 'INVALID_FRIEND_CODE';
  end if;
  select c.user_id into v_owner_id from public.friend_codes c where c.code = v_code;
  if not found then
    raise exception 'FRIEND_CODE_NOT_FOUND';
  end if;
  if v_owner_id = v_uid then
    raise exception 'OWN_FRIEND_CODE';
  end if;
  if public.are_friends(v_uid, v_owner_id) then
    raise exception 'ALREADY_FRIENDS';
  end if;
  perform public.send_friend_request(v_owner_id);
  return public.profile_json(v_owner_id);
end;
$$;

-- The pending request between the caller and someone, locked. Internal.
create or replace function public.pending_request_with(p_other uuid)
returns public.friendships
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_row public.friendships;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select * into v_row
  from public.friendships f
  where f.status = 'pending'
    and ((f.requester_id = v_uid and f.addressee_id = p_other)
      or (f.requester_id = p_other and f.addressee_id = v_uid))
  for update;
  if not found then
    raise exception 'REQUEST_NOT_FOUND';
  end if;
  return v_row;
end;
$$;

create or replace function public.cancel_friend_request(p_to uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_row public.friendships := public.pending_request_with(p_to);
begin
  if v_row.requester_id <> v_uid then
    raise exception 'NOT_ADDRESSEE';
  end if;
  delete from public.friendships f where f.id = v_row.id;
  perform public.touch_social(array[v_uid, p_to]);
end;
$$;

create or replace function public.accept_friend_request(p_from uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_row public.friendships := public.pending_request_with(p_from);
begin
  if v_row.addressee_id <> v_uid then
    raise exception 'NOT_ADDRESSEE';
  end if;
  update public.friendships f
  set status = 'accepted', responded_at = now()
  where f.id = v_row.id;
  perform public.touch_social(array[v_uid, p_from]);
end;
$$;

create or replace function public.decline_friend_request(p_from uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_row public.friendships := public.pending_request_with(p_from);
begin
  if v_row.addressee_id <> v_uid then
    raise exception 'NOT_ADDRESSEE';
  end if;
  delete from public.friendships f where f.id = v_row.id;
  perform public.touch_social(array[v_uid, p_from]);
end;
$$;

create or replace function public.unfriend(p_friend uuid)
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
  delete from public.friendships f
  where f.status = 'accepted'
    and ((f.requester_id = v_uid and f.addressee_id = p_friend)
      or (f.requester_id = p_friend and f.addressee_id = v_uid));
  if not found then
    raise exception 'NOT_FRIENDS';
  end if;
  perform public.unlink_friends(v_uid, p_friend);
  perform public.touch_social(array[v_uid, p_friend]);
end;
$$;

-- ---------------------------------------------------------------- blocks

create or replace function public.block_user(p_other uuid)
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
  if p_other = v_uid then
    raise exception 'SELF';
  end if;
  if not exists (select 1 from public.profiles p where p.id = p_other) then
    raise exception 'USER_NOT_FOUND';
  end if;
  insert into public.user_blocks (blocker_id, blocked_id)
  values (v_uid, p_other)
  on conflict do nothing;
  delete from public.friendships f
  where (f.requester_id = v_uid and f.addressee_id = p_other)
     or (f.requester_id = p_other and f.addressee_id = v_uid);
  perform public.unlink_friends(v_uid, p_other);
  perform public.touch_social(array[v_uid, p_other]);
end;
$$;

create or replace function public.unblock_user(p_other uuid)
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
  delete from public.user_blocks b where b.blocker_id = v_uid and b.blocked_id = p_other;
  if not found then
    raise exception 'NOT_BLOCKED';
  end if;
  perform public.touch_social(array[v_uid, p_other]);
end;
$$;

-- ------------------------------------------------- favorites, suggestions

create or replace function public.toggle_favorite_friend(p_friend uuid)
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
  if not public.are_friends(v_uid, p_friend) then
    raise exception 'NOT_FRIENDS';
  end if;
  delete from public.friend_favorites v where v.user_id = v_uid and v.friend_id = p_friend;
  if not found then
    insert into public.friend_favorites (user_id, friend_id)
    values (v_uid, p_friend)
    on conflict do nothing;
  end if;
  perform public.touch_social(array[v_uid]);
end;
$$;

create or replace function public.hide_suggestion(p_other uuid)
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
  if not exists (select 1 from public.profiles p where p.id = p_other) then
    raise exception 'USER_NOT_FOUND';
  end if;
  insert into public.hidden_suggestions (user_id, other_id)
  values (v_uid, p_other)
  on conflict do nothing;
  perform public.touch_social(array[v_uid]);
end;
$$;

create or replace function public.restore_suggestions()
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
  delete from public.hidden_suggestions h where h.user_id = v_uid;
  perform public.touch_social(array[v_uid]);
end;
$$;

-- ---------------------------------------------------------------- groups

-- Replaces the members of a group (duplicates ignored, order kept).
-- Internal: used by create_friend_group and set_friend_group_members.
create or replace function public.fill_friend_group(p_group_id uuid, p_member_ids uuid[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if exists (
    select 1 from unnest(p_member_ids) as t (id)
    where t.id is null or not public.are_friends(v_uid, t.id)
  ) then
    raise exception 'GROUP_MEMBER_NOT_FRIEND';
  end if;
  if (select count(distinct t.id) from unnest(p_member_ids) as t (id)) > 20 then
    raise exception 'TOO_MANY_GROUP_MEMBERS';
  end if;
  delete from public.friend_group_members gm where gm.group_id = p_group_id;
  insert into public.friend_group_members (group_id, user_id, position)
  select p_group_id, t.id, min(t.n)::int
  from unnest(p_member_ids) with ordinality as t (id, n)
  group by t.id;
end;
$$;

create or replace function public.create_friend_group(p_name text, p_member_ids uuid[])
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_id uuid;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if char_length(btrim(coalesce(p_name, ''))) not between 1 and 30 then
    raise exception 'GROUP_NAME_INVALID';
  end if;
  -- Locked so two calls can't exceed the limit together.
  perform 1 from public.profiles p where p.id = v_uid for update;
  if (select count(*) from public.friend_groups g where g.owner_id = v_uid) >= 10 then
    raise exception 'TOO_MANY_GROUPS';
  end if;
  insert into public.friend_groups (owner_id, name)
  values (v_uid, btrim(p_name))
  returning id into v_id;
  perform public.fill_friend_group(v_id, p_member_ids);
  perform public.touch_social(array[v_uid]);
  return v_id;
end;
$$;

-- Raises unless the group is the caller's own. Internal.
create or replace function public.check_own_group(p_group_id uuid)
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
  perform 1 from public.friend_groups g
  where g.id = p_group_id and g.owner_id = v_uid
  for update;
  if not found then
    raise exception 'GROUP_NOT_FOUND';
  end if;
end;
$$;

create or replace function public.rename_friend_group(p_group_id uuid, p_name text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.check_own_group(p_group_id);
  if char_length(btrim(coalesce(p_name, ''))) not between 1 and 30 then
    raise exception 'GROUP_NAME_INVALID';
  end if;
  update public.friend_groups g set name = btrim(p_name) where g.id = p_group_id;
  perform public.touch_social(array[(select auth.uid())]);
end;
$$;

create or replace function public.set_friend_group_members(p_group_id uuid, p_member_ids uuid[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.check_own_group(p_group_id);
  perform public.fill_friend_group(p_group_id, p_member_ids);
  perform public.touch_social(array[(select auth.uid())]);
end;
$$;

create or replace function public.delete_friend_group(p_group_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.check_own_group(p_group_id);
  delete from public.friend_groups g where g.id = p_group_id;
  perform public.touch_social(array[(select auth.uid())]);
end;
$$;

-- ----------------------------------------------------------- invitations

-- Adds friends to an event as pending members (the event's owner only).
create or replace function public.invite_friends(p_event_id uuid, p_friend_ids uuid[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_event public.events;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select * into v_event from public.events e where e.id = p_event_id for update;
  if not found or v_event.owner_id <> v_uid then
    raise exception 'NOT_EVENT_OWNER';
  end if;
  -- Event.effectiveStatus in Dart.
  if v_event.finished_at is not null
     or v_event.chosen_time + interval '1 day' < now() then
    raise exception 'EVENT_FINISHED';
  end if;
  if exists (
    select 1 from unnest(p_friend_ids) as t (id)
    where t.id is null or not public.are_friends(v_uid, t.id)
  ) then
    raise exception 'NOT_FRIENDS';
  end if;
  if exists (
    select 1 from public.event_members m
    where m.event_id = p_event_id and m.user_id = any (p_friend_ids)
  ) then
    raise exception 'ALREADY_EVENT_MEMBER';
  end if;
  insert into public.event_members (event_id, user_id, role, rsvp)
  select distinct p_event_id, t.id, 'member', 'pending'
  from unnest(p_friend_ids) as t (id)
  on conflict (event_id, user_id) do nothing;
  perform public.touch_social(p_friend_ids || v_uid);
end;
$$;

revoke execute on function public.friends_overview() from public, anon;
grant execute on function public.friends_overview() to authenticated;
revoke execute on function public.search_users(text) from public, anon;
grant execute on function public.search_users(text) to authenticated;
revoke execute on function public.my_friend_code() from public, anon;
grant execute on function public.my_friend_code() to authenticated;
revoke execute on function public.send_friend_request(uuid) from public, anon;
grant execute on function public.send_friend_request(uuid) to authenticated;
revoke execute on function public.send_friend_request_by_code(text) from public, anon;
grant execute on function public.send_friend_request_by_code(text) to authenticated;
revoke execute on function public.pending_request_with(uuid) from public, anon, authenticated;
revoke execute on function public.cancel_friend_request(uuid) from public, anon;
grant execute on function public.cancel_friend_request(uuid) to authenticated;
revoke execute on function public.accept_friend_request(uuid) from public, anon;
grant execute on function public.accept_friend_request(uuid) to authenticated;
revoke execute on function public.decline_friend_request(uuid) from public, anon;
grant execute on function public.decline_friend_request(uuid) to authenticated;
revoke execute on function public.unfriend(uuid) from public, anon;
grant execute on function public.unfriend(uuid) to authenticated;
revoke execute on function public.block_user(uuid) from public, anon;
grant execute on function public.block_user(uuid) to authenticated;
revoke execute on function public.unblock_user(uuid) from public, anon;
grant execute on function public.unblock_user(uuid) to authenticated;
revoke execute on function public.toggle_favorite_friend(uuid) from public, anon;
grant execute on function public.toggle_favorite_friend(uuid) to authenticated;
revoke execute on function public.hide_suggestion(uuid) from public, anon;
grant execute on function public.hide_suggestion(uuid) to authenticated;
revoke execute on function public.restore_suggestions() from public, anon;
grant execute on function public.restore_suggestions() to authenticated;
revoke execute on function public.fill_friend_group(uuid, uuid[]) from public, anon, authenticated;
revoke execute on function public.create_friend_group(text, uuid[]) from public, anon;
grant execute on function public.create_friend_group(text, uuid[]) to authenticated;
revoke execute on function public.check_own_group(uuid) from public, anon, authenticated;
revoke execute on function public.rename_friend_group(uuid, text) from public, anon;
grant execute on function public.rename_friend_group(uuid, text) to authenticated;
revoke execute on function public.set_friend_group_members(uuid, uuid[]) from public, anon;
grant execute on function public.set_friend_group_members(uuid, uuid[]) to authenticated;
revoke execute on function public.delete_friend_group(uuid) from public, anon;
grant execute on function public.delete_friend_group(uuid) to authenticated;
revoke execute on function public.invite_friends(uuid, uuid[]) from public, anon;
grant execute on function public.invite_friends(uuid, uuid[]) to authenticated;

-- -------------------------------------------------------------- realtime

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'social_pulse'
  ) then
    alter publication supabase_realtime add table public.social_pulse;
  end if;
end;
$$;
