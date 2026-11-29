-- 0001_profiles.sql
-- Purpose: user profiles, 1:1 with auth.users, created by a trigger on
--          sign-up from raw_user_meta_data->>'full_name' (fallback: the
--          part of the e-mail before "@").
-- Depends on: Supabase auth schema only.
-- Run order: 1 (before 0002_events.sql). Re-runnable.
--
-- Grants: the project does NOT grant API access to new tables
-- automatically, so privileges are granted here explicitly (least
-- privilege). RLS is enabled explicitly. Nothing is granted to anon.

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text not null check (char_length(full_name) between 1 and 100),
  avatar_url text,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

-- No inserts (the trigger creates rows), no deletes (cascade from
-- auth.users). Users update only their name and avatar.
revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;
grant update (full_name, avatar_url) on public.profiles to authenticated;

-- Select: only my own profile for now; 0002_events.sql replaces this
-- policy with "mine or someone I share an event with".
drop policy if exists profiles_select_own on public.profiles;
create policy profiles_select_own on public.profiles
  for select to authenticated
  using (id = (select auth.uid()));

-- Update: only my own row (columns limited by the grant above).
drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- Creates the profile when a user signs up.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name)
  values (
    new.id,
    left(
      coalesce(
        nullif(btrim(new.raw_user_meta_data ->> 'full_name'), ''),
        split_part(new.email, '@', 1)
      ),
      100
    )
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

-- Trigger function: called by the trigger only, never by clients
-- (deliberately not granted to authenticated).
revoke execute on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();
