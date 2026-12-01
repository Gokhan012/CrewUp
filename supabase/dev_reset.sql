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
-- Covers 0001-0009, in reverse order. Extend it with every new migration.
-- Files and buckets are NOT deleted: empty "event-photos" and "avatars"
-- in the dashboard (Storage).

-- 0009_messages.sql
drop function if exists public.send_message(text, text);
drop policy if exists profiles_select_conversation on public.profiles;
drop table if exists public.messages;
drop table if exists public.conversations;
drop function if exists public.my_conversations();
drop function if exists public.mark_conversation_read(text);
drop function if exists public.open_conversation(uuid);
drop function if exists public.has_conversation_with(uuid);

-- 0008_friends.sql
drop function if exists public.decline_friend_request(uuid);
drop function if exists public.accept_friend_request(uuid);
drop function if exists public.cancel_friend_request(uuid);
drop function if exists public.pending_request_with(uuid);
drop policy if exists profiles_select_linked on public.profiles;
drop table if exists public.social_pulse;
drop table if exists public.friend_codes;
drop table if exists public.hidden_suggestions;
drop table if exists public.friend_group_members;
drop table if exists public.friend_groups;
drop table if exists public.friend_favorites;
drop table if exists public.user_blocks;
drop table if exists public.friendships;
drop function if exists public.invite_friends(uuid, uuid[]);
drop function if exists public.delete_friend_group(uuid);
drop function if exists public.set_friend_group_members(uuid, uuid[]);
drop function if exists public.rename_friend_group(uuid, text);
drop function if exists public.check_own_group(uuid);
drop function if exists public.create_friend_group(text, uuid[]);
drop function if exists public.fill_friend_group(uuid, uuid[]);
drop function if exists public.restore_suggestions();
drop function if exists public.hide_suggestion(uuid);
drop function if exists public.toggle_favorite_friend(uuid);
drop function if exists public.unblock_user(uuid);
drop function if exists public.block_user(uuid);
drop function if exists public.unfriend(uuid);
drop function if exists public.send_friend_request_by_code(text);
drop function if exists public.send_friend_request(uuid);
drop function if exists public.my_friend_code();
drop function if exists public.search_users(text);
drop function if exists public.friends_overview();
drop function if exists public.unlink_friends(uuid, uuid);
drop function if exists public.touch_social(uuid[]);
drop function if exists public.turkish_lower(text);
drop function if exists public.profile_json(uuid);
drop function if exists public.is_linked_with(uuid);
drop function if exists public.friend_ids(uuid);
drop function if exists public.is_blocked_between(uuid, uuid);
drop function if exists public.are_friends(uuid, uuid);

-- 0007_photos.sql
drop function if exists public.add_photos(uuid, text[], int[], int[]);
drop policy if exists profiles_select_album on public.profiles;
drop policy if exists event_photos_select on storage.objects;
drop policy if exists event_photos_insert on storage.objects;
drop policy if exists event_photos_delete on storage.objects;
drop policy if exists avatars_select_own on storage.objects;
drop policy if exists avatars_insert_own on storage.objects;
drop policy if exists avatars_delete_own on storage.objects;
alter table if exists public.profiles drop constraint if exists profiles_avatar_path_shape;
drop table if exists public.photos;
drop function if exists public.delete_photo(uuid);
drop function if exists public.check_photo_upload(uuid, int);
drop function if exists public.shares_album_with(uuid);
drop function if exists public.can_add_photos(uuid);
drop function if exists public.path_uuid(text, int);

-- 0006_expenses.sql
drop function if exists public.add_settlement(uuid, uuid, uuid, bigint);
drop function if exists public.update_expense(uuid, text, bigint, uuid, text, uuid[], bigint[], text);
drop function if exists public.add_expense(uuid, text, bigint, uuid, text, uuid[], bigint[], text);
drop policy if exists profiles_select_expense_history on public.profiles;
drop table if exists public.settlements;
drop table if exists public.expense_shares;
drop table if exists public.expenses;
drop function if exists public.delete_settlement(uuid);
drop function if exists public.delete_expense(uuid);
drop function if exists public.expense_set_shares(uuid, bigint, text, uuid[], bigint[]);
drop function if exists public.expense_check_input(uuid, text, bigint, uuid, text, uuid[], bigint[], text);
drop function if exists public.expense_balance(uuid, uuid);
drop function if exists public.shares_expense_history_with(uuid);
drop function if exists public.can_see_expense(uuid);

-- 0005_notifications.sql
drop trigger if exists tasks_notify on public.tasks;
drop trigger if exists events_notify on public.events;
drop trigger if exists event_members_notify on public.event_members;
drop table if exists public.notifications;
drop function if exists public.tasks_notify();
drop function if exists public.events_notify();
drop function if exists public.event_members_notify();
drop function if exists public.notify_members(text, uuid, uuid, uuid[], jsonb);

-- 0004_tasks.sql
drop function if exists public.update_task(uuid, text, text, text);
drop function if exists public.add_task(uuid, text, text, text);
drop table if exists public.tasks;
drop function if exists public.set_task_done(uuid, boolean);
drop function if exists public.release_task(uuid);
drop function if exists public.claim_task(uuid);
drop function if exists public.delete_task(uuid);
drop function if exists public.task_check_input(text, text, text);

-- 0003_poll.sql
alter table if exists public.events drop constraint if exists events_chosen_option_id_fkey;
drop function if exists public.add_time_option(uuid, timestamptz);
drop table if exists public.time_votes;
drop table if exists public.time_options;
drop function if exists public.clear_chosen_time(uuid);
drop function if exists public.choose_time_option(uuid, uuid);
drop function if exists public.toggle_time_vote(uuid);
drop function if exists public.remove_time_option(uuid);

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
