-- dev_reset.sql
--
-- ######################################################################
-- ##                                                                  ##
-- ##   WARNING: DESTROYS ALL APP DATA. DEVELOPMENT RESTARTS ONLY.     ##
-- ##                                                                  ##
-- ##   Drops every table, function and trigger created by the files   ##
-- ##   in supabase/migrations/, with all events, members and          ##
-- ##   profiles in them. Never run it on a project with real data.    ##
-- ##   Auth users (auth.users) are NOT deleted; delete them in the    ##
-- ##   dashboard (Authentication → Users) if you want a clean start.  ##
-- ##   After running it, run the migrations again in order.           ##
-- ##                                                                  ##
-- ######################################################################
--
-- Covers: 0001_profiles.sql, 0002_events.sql. Extend it with every new
-- migration (in reverse order).

-- 0002_events.sql
drop function if exists public.leave_event(uuid);
drop function if exists public.get_event_preview_by_code(text);
drop function if exists public.join_event_by_code(text);
drop function if exists public.create_event(text, text, text, text, bigint);
drop function if exists public.generate_invite_code();
drop trigger if exists events_guard_immutable on public.events;
drop function if exists public.events_guard_immutable();
drop policy if exists profiles_select_own_or_co_member on public.profiles;
-- Dropping the tables also removes them from the supabase_realtime
-- publication and drops their policies.
drop table if exists public.event_members;
drop table if exists public.events;
drop function if exists public.shares_event_with(uuid);
drop function if exists public.is_event_owner(uuid);
drop function if exists public.is_event_member(uuid);

-- 0001_profiles.sql
drop trigger if exists on_auth_user_created on auth.users;
drop function if exists public.handle_new_user();
drop table if exists public.profiles;
