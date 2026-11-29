import '../domain/event.dart';
import '../domain/event_draft.dart';
import '../domain/event_member.dart';

/// What a non-member may see of an event before joining it by code.
/// In the Supabase step this comes from a `security definer` function,
/// because RLS hides the event itself.
class EventInvitePreview {
  const EventInvitePreview({
    required this.eventId,
    required this.title,
    required this.category,
    required this.ownerName,
    required this.memberCount,
  });

  /// Null when I'm not a member: the backend reveals the id only to
  /// members (the fake can't tell and always returns it).
  final String? eventId;
  final String title;
  final EventCategory category;
  final String ownerName;
  final int memberCount;
}

/// Events and their members. Every method throws an `EventFailure` on error.
/// `userId` parameters are the acting, signed-in user (auth.uid() in the
/// backend).
abstract interface class EventRepository {
  /// Events the user is a member of, with their membership; updates live.
  Stream<List<MyEvent>> watchMyEvents(String userId);

  /// The event, or null once it is deleted.
  Stream<Event?> watchEvent(String eventId);

  /// Members of the event, in join order.
  Stream<List<EventMember>> watchMembers(String eventId);

  /// Creates the event with a fresh invite code; the creator becomes its
  /// owner with rsvp yes.
  Future<Event> createEvent(EventDraft draft, {required String userId});

  /// Owner only.
  Future<Event> updateEvent(
    String eventId,
    EventDraft draft, {
    required String userId,
  });

  /// Owner only; removes the members too.
  Future<void> deleteEvent(String eventId, {required String userId});

  Future<EventInvitePreview> findByInviteCode(String code);

  /// Joins with rsvp pending, or returns the existing membership.
  Future<EventMember> joinByCode(String code, {required String userId});

  Future<void> setRsvp(String eventId, Rsvp rsvp, {required String userId});

  /// Owner only: marks the event finished, or reopens it.
  Future<Event> setFinished(
    String eventId, {
    required bool finished,
    required String userId,
  });

  /// Members only; the owner can't leave, and nobody leaves with a
  /// non-zero expense balance.
  Future<void> leaveEvent(String eventId, {required String userId});
}
