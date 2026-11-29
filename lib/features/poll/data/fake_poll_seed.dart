import '../../events/domain/event.dart';
import '../domain/time_option.dart';

// Seeded users from fake_auth_seed.dart.
const _ece = 'user-1';
const _mert = 'user-2';
const _selin = 'user-3';
const _berk = 'user-4';

/// Poll seed matching fake_event_seed.dart: open polls (with ties) for
/// "Abant Kampı" and "Film Gecesi"; closed polls whose chosen option has the
/// event's chosenTime for the others.
({List<TimeOption> options, List<TimeVote> votes}) fakeSeedPoll(
  Event? Function(String eventId) findEvent,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);
  DateTime inDays(int days, int hour, [int minute = 0]) =>
      today.add(Duration(days: days, hours: hour, minutes: minute));

  final options = <TimeOption>[];
  final votes = <TimeVote>[];

  void poll(String eventId, List<DateTime> times, List<List<String>> voters) {
    final event = findEvent(eventId);
    if (event == null) return;
    for (final (i, time) in times.indexed) {
      final id = 'option-${eventId.split('-').last}-${i + 1}';
      final created = event.createdAt.add(Duration(hours: 1, minutes: i));
      options.add(
        TimeOption(
          id: id,
          eventId: eventId,
          startsAt: time,
          createdBy: event.ownerId,
          createdAt: created,
        ),
      );
      for (final (j, userId) in voters[i].indexed) {
        votes.add(
          TimeVote(
            optionId: id,
            userId: userId,
            createdAt: created.add(Duration(hours: 2 + j)),
          ),
        );
      }
    }
  }

  /// Closed poll: option 1 is the event's chosen time.
  void closed(String eventId, List<DateTime> others, List<List<String>> v) {
    final chosen = findEvent(eventId)?.chosenTime;
    if (chosen != null) poll(eventId, [chosen, ...others], v);
  }

  // Abant Kampı (owner Mert): options 1 and 2 tie at 2 votes; 1 is earlier.
  poll(
    'event-2',
    [inDays(12, 10), inDays(19, 10), inDays(26, 10)],
    [
      [_mert, _selin],
      [_mert, _berk],
      [_selin],
    ],
  );
  // Film Gecesi (owner Berk): options 1 and 3 tie at 2 votes; 1 is earlier.
  poll(
    'event-4',
    [inDays(3, 20, 30), inDays(5, 21), inDays(6, 20), inDays(9, 21)],
    [
      [_berk, _ece],
      [_berk],
      [_mert, _ece],
      [],
    ],
  );
  closed(
    'event-1',
    [inDays(5, 11), inDays(11, 10)],
    [
      [_ece, _mert, _berk],
      [_mert],
      [],
    ],
  );
  closed(
    'event-3',
    [inDays(11, 20)],
    [
      [_selin, _ece],
      [_berk],
    ],
  );
  closed('event-5', [], [
    [_mert, _ece, _berk],
  ]);

  return (options: options, votes: votes);
}
