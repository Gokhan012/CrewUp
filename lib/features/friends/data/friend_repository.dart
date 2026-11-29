import '../../events/domain/event.dart';
import '../domain/friend.dart';
import '../domain/friend_groups.dart';
import '../domain/friendship.dart';

/// Friends, requests, suggestions and user search. Every method throws a
/// `FriendFailure` on error; `userId` is the acting, signed-in user. Fake
/// mode only for now (step 7e adds the backend); the UI is hidden behind
/// `Capabilities.friends` in Supabase mode.
abstract interface class FriendRepository {
  /// Friends, requests and suggestions; updates live.
  Stream<FriendsOverview> watchOverview(String userId);

  /// "Kullanıcı ara": limited profiles only; empty below the minimum
  /// query length.
  Future<List<UserMatch>> searchUsers(String query, {required String userId});

  Future<void> sendRequest(String toUserId, {required String userId});

  /// Withdraws my pending request to [toUserId].
  Future<void> cancelRequest(String toUserId, {required String userId});

  Future<void> acceptRequest(String fromUserId, {required String userId});

  Future<void> declineRequest(String fromUserId, {required String userId});

  Future<void> unfriend(String friendId, {required String userId});

  /// Removes any friendship or request with [otherId], both ways.
  Future<void> block(String otherId, {required String userId});

  /// Adds friends as pending members of my event (owner only, not
  /// finished, not members yet).
  Future<void> inviteToEvent(
    String eventId,
    List<String> friendIds, {
    required String userId,
  });

  /// My events [friendId] can be invited to: mine, not finished, the
  /// friend not a member yet.
  Future<List<Event>> invitableEvents(
    String friendId, {
    required String userId,
  });

  /// Stars or unstars a friend.
  Future<void> toggleFavorite(String friendId, {required String userId});

  Future<FriendGroup> createGroup(
    String name,
    List<String> memberIds, {
    required String userId,
  });

  Future<void> renameGroup(
    String groupId,
    String name, {
    required String userId,
  });

  Future<void> setGroupMembers(
    String groupId,
    List<String> memberIds, {
    required String userId,
  });

  Future<void> deleteGroup(String groupId, {required String userId});

  /// "Gizle": [otherId] is no longer suggested to me.
  Future<void> hideSuggestion(String otherId, {required String userId});

  /// "Gizlenenleri göster".
  Future<void> restoreSuggestions({required String userId});

  /// Lifts my block of [otherId]; the friendship does not come back.
  Future<void> unblock(String otherId, {required String userId});

  /// My personal friend code ([FriendCode]).
  Future<String> friendCode({required String userId});

  /// Sends a request to the owner of [code]; returns their limited
  /// profile. Throws [InvalidFriendCode], [FriendCodeNotFound],
  /// [OwnFriendCode], [AlreadyFriends], [FriendBlocked] or
  /// [FriendshipExists].
  Future<PublicProfile> sendRequestByCode(
    String code, {
    required String userId,
  });
}
