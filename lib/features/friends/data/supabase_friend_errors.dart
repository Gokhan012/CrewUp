import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_network.dart';
import '../domain/friendship.dart';

FriendFailure mapFriendError(Object error) {
  if (error is FriendFailure) return error;
  if (error is PostgrestException) {
    switch (error.message.trim()) {
      case 'SELF':
        return const SelfFriendship();
      case 'USER_NOT_FOUND':
        return const UserNotFound();
      case 'FRIENDSHIP_EXISTS':
        return const FriendshipExists();
      case 'REQUEST_NOT_FOUND':
        return const RequestNotFound();
      case 'NOT_ADDRESSEE':
        return const NotAddressee();
      case 'NOT_FRIENDS':
        return const NotFriends();
      case 'FRIEND_BLOCKED':
        return const FriendBlocked();
      case 'NOT_BLOCKED':
        return const NotBlocked();
      case 'NOT_EVENT_OWNER':
        return const NotEventOwnerToInvite();
      case 'EVENT_FINISHED':
        return const EventFinishedForInvite();
      case 'ALREADY_EVENT_MEMBER':
        return const AlreadyEventMember();
      case 'GROUP_NAME_INVALID':
        return const GroupNameInvalid();
      case 'TOO_MANY_GROUPS':
        return const TooManyGroups();
      case 'TOO_MANY_GROUP_MEMBERS':
        return const TooManyGroupMembers();
      case 'GROUP_MEMBER_NOT_FRIEND':
        return const GroupMemberNotFriend();
      case 'GROUP_NOT_FOUND':
        return const GroupNotFound();
      case 'INVALID_FRIEND_CODE':
        return const InvalidFriendCode();
      case 'FRIEND_CODE_NOT_FOUND':
        return const FriendCodeNotFound();
      case 'OWN_FRIEND_CODE':
        return const OwnFriendCode();
      case 'ALREADY_FRIENDS':
        return const AlreadyFriends();
      case 'NOT_AUTHENTICATED':
        return UnknownFriendFailure(error);
    }
  }
  if (isSupabaseNetworkError(error)) return const FriendNetworkFailure();
  return UnknownFriendFailure(error);
}
