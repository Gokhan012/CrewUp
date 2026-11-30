import '../domain/event.dart';
import '../domain/event_draft.dart';
import '../domain/event_member.dart';

class EventInvitePreview {
  const EventInvitePreview({
    required this.eventId,
    required this.title,
    required this.category,
    required this.ownerName,
    required this.memberCount,
  });

  final String? eventId;
  final String title;
  final EventCategory category;
  final String ownerName;
  final int memberCount;
}

abstract interface class EventRepository {
  Stream<List<MyEvent>> watchMyEvents(String userId);

  Stream<Event?> watchEvent(String eventId);

  Stream<List<EventMember>> watchMembers(String eventId);

  Future<Event> createEvent(EventDraft draft, {required String userId});

  Future<Event> updateEvent(
    String eventId,
    EventDraft draft, {
    required String userId,
  });

  Future<void> deleteEvent(String eventId, {required String userId});

  Future<EventInvitePreview> findByInviteCode(String code);

  Future<EventMember> joinByCode(String code, {required String userId});

  Future<void> setRsvp(String eventId, Rsvp rsvp, {required String userId});

  Future<Event> setFinished(
    String eventId, {
    required bool finished,
    required String userId,
  });

  Future<void> leaveEvent(String eventId, {required String userId});
}
