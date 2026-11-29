import 'event.dart';

enum MemberRole { owner, member }

enum Rsvp { pending, yes, no, maybe }

/// Membership of a user in an event. Maps 1:1 to a row of the future
/// `event_members` table (event_id, user_id, role, rsvp, joined_at).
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

/// An event together with the current user's membership in it.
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

/// Events I was invited to and haven't answered ("Etkinlik Davetleri").
List<MyEvent> pendingInvites(List<MyEvent> events) =>
    events.where((e) => e.membership.rsvp == Rsvp.pending).toList()
      ..sort((a, b) => compareByUpcoming(a.event, b.event));

/// Planned events (effective status at [now]) I said yes or maybe to
/// ("Yaklaşan Etkinlikler").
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
