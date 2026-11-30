import 'event.dart';

enum MemberRole { owner, member }

enum Rsvp { pending, yes, no, maybe }

class EventMember {
  const EventMember({
    required this.eventId,
    required this.userId,
    required this.role,
    required this.rsvp,
    required this.joinedAt,
  });

  final String eventId;
  final String userId;
  final MemberRole role;
  final Rsvp rsvp;
  final DateTime joinedAt;

  bool get isOwner => role == MemberRole.owner;

  EventMember copyWith({Rsvp? rsvp}) => EventMember(
    eventId: eventId,
    userId: userId,
    role: role,
    rsvp: rsvp ?? this.rsvp,
    joinedAt: joinedAt,
  );

  @override
  bool operator ==(Object other) =>
      other is EventMember &&
      other.eventId == eventId &&
      other.userId == userId &&
      other.role == role &&
      other.rsvp == rsvp &&
      other.joinedAt == joinedAt;

  @override
  int get hashCode => Object.hash(eventId, userId, role, rsvp, joinedAt);

  @override
  String toString() => 'EventMember($eventId, $userId, $role, $rsvp)';
}

class MyEvent {
  const MyEvent(this.event, this.membership);

  final Event event;
  final EventMember membership;

  @override
  bool operator ==(Object other) =>
      other is MyEvent &&
      other.event == event &&
      other.membership == membership;

  @override
  int get hashCode => Object.hash(event, membership);
}

List<MyEvent> pendingInvites(List<MyEvent> events) =>
    events.where((e) => e.membership.rsvp == Rsvp.pending).toList()
      ..sort((a, b) => compareByUpcoming(a.event, b.event));

List<MyEvent> upcomingEvents(List<MyEvent> events, DateTime now) =>
    events
        .where(
          (e) =>
              !e.event.isFinished(now) &&
              (e.membership.rsvp == Rsvp.yes ||
                  e.membership.rsvp == Rsvp.maybe),
        )
        .toList()
      ..sort((a, b) => compareByUpcoming(a.event, b.event));
