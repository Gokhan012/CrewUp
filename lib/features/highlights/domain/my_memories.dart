import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';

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
