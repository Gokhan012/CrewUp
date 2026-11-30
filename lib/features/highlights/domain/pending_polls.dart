import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';
import '../../poll/domain/time_option.dart';

class PendingPoll {
  const PendingPoll(this.event, this.optionCount);

  final Event event;
  final int optionCount;
}

List<PendingPoll> pendingPolls({
  required List<MyEvent> events,
  required Map<String, (List<TimeOption>, List<TimeVote>)> pollsByEvent,
  required String userId,
  required DateTime now,
}) {
  final sorted = events.where((e) => hasOpenPoll(e, now)).toList()
    ..sort((a, b) => compareByUpcoming(a.event, b.event));
  return [
    for (final e in sorted)
      if (pollsByEvent[e.event.id] case (final options, final votes)
          when options.isNotEmpty && !votes.any((v) => v.userId == userId))
        PendingPoll(e.event, options.length),
  ];
}

bool hasOpenPoll(MyEvent e, DateTime now) =>
    e.membership.rsvp != Rsvp.no &&
    e.event.chosenTime == null &&
    !e.event.isFinished(now);
