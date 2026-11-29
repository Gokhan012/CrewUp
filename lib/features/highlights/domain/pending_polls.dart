import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';
import '../../poll/domain/time_option.dart';

/// An open poll waiting for my vote.
class PendingPoll {
  const PendingPoll(this.event, this.optionCount);

  final Event event;
  final int optionCount;
}

/// Events whose time poll can still be voted on (open at [now]; see
/// [hasOpenPoll]) where [userId] has no vote yet, in upcoming order.
/// [pollsByEvent]: event id → its options and votes.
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

/// The event's time is still open (no chosen time, not finished) and I
/// haven't declined it.
bool hasOpenPoll(MyEvent e, DateTime now) =>
    e.membership.rsvp != Rsvp.no &&
    e.event.chosenTime == null &&
    !e.event.isFinished(now);
