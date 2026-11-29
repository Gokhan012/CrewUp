import '../../events/domain/event_member.dart';

/// Who is notified of an action, mirroring the future SQL triggers.
/// Recipients are current members of the event, never the actor, sorted
/// by user id.
abstract final class NotificationRecipients {
  static List<String> _of(
    Iterable<String> candidates,
    List<EventMember> members,
    String actorId,
  ) {
    final memberIds = {for (final m in members) m.userId};
    return {
      for (final id in candidates)
        if (id != actorId && memberIds.contains(id)) id,
    }.toList()..sort();
  }

  static Iterable<String> _owners(List<EventMember> members) => [
    for (final m in members)
      if (m.isOwner) m.userId,
  ];

  static Iterable<String> _nonOwners(List<EventMember> members) => [
    for (final m in members)
      if (!m.isOwner) m.userId,
  ];

  /// memberJoined: the owner.
  static List<String> memberJoined(List<EventMember> members, String actorId) =>
      _of(_owners(members), members, actorId);

  /// rsvpChanged: the owner.
  static List<String> rsvpChanged(List<EventMember> members, String actorId) =>
      _of(_owners(members), members, actorId);

  /// timeChosen / timeCleared: everyone but the owner.
  static List<String> timeChanged(List<EventMember> members, String actorId) =>
      _of(_nonOwners(members), members, actorId);

  /// taskClaimed: the owner and the task's creator.
  static List<String> taskClaimed(
    List<EventMember> members,
    String actorId, {
    required String taskCreatorId,
  }) => _of([..._owners(members), taskCreatorId], members, actorId);

  /// expenseAdded: everyone with a share in it.
  static List<String> expenseAdded(
    List<EventMember> members,
    String actorId, {
    required Iterable<String> shareUserIds,
  }) => _of(shareUserIds, members, actorId);

  /// settlementRecorded: the other party.
  static List<String> settlementRecorded(
    List<EventMember> members,
    String actorId, {
    required String fromUserId,
    required String toUserId,
  }) => _of([fromUserId, toUserId], members, actorId);

  /// photosAdded: everyone but the uploader (one notification per upload).
  static List<String> photosAdded(List<EventMember> members, String actorId) =>
      _of([for (final m in members) m.userId], members, actorId);

  /// eventFinished: everyone but the owner.
  static List<String> eventFinished(
    List<EventMember> members,
    String actorId,
  ) => _of(_nonOwners(members), members, actorId);
}
