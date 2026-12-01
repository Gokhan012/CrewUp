import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/supabase_realtime.dart';
import '../../auth/data/avatar_files.dart';
import '../../events/data/event_rows.dart';
import '../../events/domain/event.dart';
import '../domain/friend.dart';
import '../domain/friend_groups.dart';
import '../domain/friendship.dart';
import 'friend_repository.dart';
import 'friend_rows.dart';
import 'supabase_friend_errors.dart';

class SupabaseFriendRepository implements FriendRepository {
  SupabaseFriendRepository(this._client, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final SupabaseClient _client;
  final DateTime Function() _now;

  late final _rows = FriendRows((path) => AvatarFiles.publicUrl(_client, path));

  Future<T> _guard<T>(String operation, Future<T> Function() action) async {
    try {
      return await action();
    } catch (error, stack) {
      AppLogger.error('FRIENDS', operation, error, stack);
      throw mapFriendError(error);
    }
  }

  Future<void> _call(
    String operation,
    String function, [
    Map<String, dynamic>? params,
  ]) => _guard('friends.$operation', () async {
    await _client.rpc(function, params: params);
  });

  @override
  Stream<FriendsOverview> watchOverview(String userId) => realtimeQuery(
    client: _client,
    name: 'friends',
    fetch: () => _guard('friends.watch', () async {
      final json = await _client.rpc('friends_overview');
      return _rows.overview(json as Map<String, dynamic>);
    }),
    listen: (channel, refresh) {
      for (final table in const ['social_pulse', 'event_members']) {
        channel.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: table,
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) => refresh(),
        );
      }
      return channel;
    },
  );

  @override
  Future<List<UserMatch>> searchUsers(String query, {required String userId}) =>
      _guard('friends.search', () async {
        if (query.trim().runes.length < userSearchMinLength) return const [];
        final json = await _client.rpc(
          'search_users',
          params: {'p_query': query},
        );
        return _rows.matches(json);
      });

  @override
  Future<void> sendRequest(String toUserId, {required String userId}) =>
      _call('sendRequest', 'send_friend_request', {'p_to': toUserId});

  @override
  Future<void> cancelRequest(String toUserId, {required String userId}) =>
      _call('cancelRequest', 'cancel_friend_request', {'p_to': toUserId});

  @override
  Future<void> acceptRequest(String fromUserId, {required String userId}) =>
      _call('acceptRequest', 'accept_friend_request', {'p_from': fromUserId});

  @override
  Future<void> declineRequest(String fromUserId, {required String userId}) =>
      _call('declineRequest', 'decline_friend_request', {'p_from': fromUserId});

  @override
  Future<void> unfriend(String friendId, {required String userId}) =>
      _call('unfriend', 'unfriend', {'p_friend': friendId});

  @override
  Future<void> block(String otherId, {required String userId}) =>
      _call('block', 'block_user', {'p_other': otherId});

  @override
  Future<void> unblock(String otherId, {required String userId}) =>
      _call('unblock', 'unblock_user', {'p_other': otherId});

  @override
  Future<void> toggleFavorite(String friendId, {required String userId}) =>
      _call('toggleFavorite', 'toggle_favorite_friend', {'p_friend': friendId});

  @override
  Future<void> hideSuggestion(String otherId, {required String userId}) =>
      _call('hideSuggestion', 'hide_suggestion', {'p_other': otherId});

  @override
  Future<void> restoreSuggestions({required String userId}) =>
      _call('restoreSuggestions', 'restore_suggestions');

  @override
  Future<void> inviteToEvent(
    String eventId,
    List<String> friendIds, {
    required String userId,
  }) => _call('invite', 'invite_friends', {
    'p_event_id': eventId,
    'p_friend_ids': friendIds,
  });

  @override
  Future<List<Event>> invitableEvents(
    String friendId, {
    required String userId,
  }) => _guard('friends.invitableEvents', () async {
    final rows = await _client
        .from('events')
        .select('*, event_members(user_id)')
        .eq('owner_id', userId)
        .order('created_at');
    final now = _now();
    return [
      for (final row in rows)
        if (EventRows.event(row) case final event
            when canInviteFriend(
              event: event,
              me: userId,
              friendId: friendId,
              memberIds: [
                for (final m in row['event_members'] as List<dynamic>)
                  (m as Map<String, dynamic>)['user_id'] as String,
              ],
              now: now,
            ))
          event,
    ];
  });

  @override
  Future<FriendGroup> createGroup(
    String name,
    List<String> memberIds, {
    required String userId,
  }) => _guard('friends.createGroup', () async {
    final id = await _client.rpc(
      'create_friend_group',
      params: {'p_name': name, 'p_member_ids': memberIds},
    );
    return FriendGroup(
      id: id as String,
      ownerId: userId,
      name: name.trim(),
      memberIds: memberIds.toSet().toList(),
    );
  });

  @override
  Future<void> renameGroup(
    String groupId,
    String name, {
    required String userId,
  }) => _call('renameGroup', 'rename_friend_group', {
    'p_group_id': groupId,
    'p_name': name,
  });

  @override
  Future<void> setGroupMembers(
    String groupId,
    List<String> memberIds, {
    required String userId,
  }) => _call('setGroupMembers', 'set_friend_group_members', {
    'p_group_id': groupId,
    'p_member_ids': memberIds,
  });

  @override
  Future<void> deleteGroup(String groupId, {required String userId}) =>
      _call('deleteGroup', 'delete_friend_group', {'p_group_id': groupId});

  @override
  Future<String> friendCode({required String userId}) =>
      _guard('friends.code', () async {
        return await _client.rpc('my_friend_code') as String;
      });

  @override
  Future<PublicProfile> sendRequestByCode(
    String code, {
    required String userId,
  }) => _guard('friends.sendRequestByCode', () async {
    final normalized = FriendCode.normalize(code);
    if (normalized == null) throw const InvalidFriendCode();
    final json = await _client.rpc(
      'send_friend_request_by_code',
      params: {'p_code': normalized},
    );
    return _rows.profile(json as Map<String, dynamic>);
  });
}
