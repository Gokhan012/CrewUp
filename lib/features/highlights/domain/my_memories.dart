import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';

/// My finished events (at [now]) that I took part in, the most recently
/// finished first: the events with memory stories and an album.
List<Event> finishedEvents(List<MyEvent> events, DateTime now) {
  final finished = [
    for (final e in events)
      if (e.membership.rsvp != Rsvp.no &&
          e.membership.rsvp != Rsvp.pending &&
          e.event.isFinished(now))
        e.event,
  ];
  return finished
    ..sort((a, b) => b.finishedTime(now)!.compareTo(a.finishedTime(now)!));
}
