import '../../events/domain/event.dart';
import '../domain/friend.dart';
import '../domain/friend_groups.dart';
import '../domain/friendship.dart';

abstract interface class FriendRepository {
  Stream<FriendsOverview> watchOverview(String userId);

  Future<List<UserMatch>> searchUsers(String query, {required String userId});

  Future<void> sendRequest(String toUserId, {required String userId});

  Future<void> cancelRequest(String toUserId, {required String userId});

  Future<void> acceptRequest(String fromUserId, {required String userId});

  Future<void> declineRequest(String fromUserId, {required String userId});

  Future<void> unfriend(String friendId, {required String userId});

  Future<void> block(String otherId, {required String userId});

  Future<void> inviteToEvent(
    String eventId,
    List<String> friendIds, {
    required String userId,
  });

  Future<List<Event>> invitableEvents(
    String friendId, {
    required String userId,
  });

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

  Future<void> hideSuggestion(String otherId, {required String userId});

  Future<void> restoreSuggestions({required String userId});

  Future<void> unblock(String otherId, {required String userId});

  Future<String> friendCode({required String userId});

  Future<PublicProfile> sendRequestByCode(
    String code, {
    required String userId,
  });
}
