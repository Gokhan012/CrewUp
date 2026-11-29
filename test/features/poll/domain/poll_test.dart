import 'package:etkinlik_organizatoru/features/poll/domain/poll.dart';
import 'package:etkinlik_organizatoru/features/poll/domain/time_option.dart';
import 'package:flutter_test/flutter_test.dart';

final _created = DateTime(2026, 11, 1);

TimeOption _option(String id, DateTime startsAt) => TimeOption(
  id: id,
  eventId: 'e',
  startsAt: startsAt,
  createdBy: 'owner',
  createdAt: _created,
);

TimeVote _vote(String optionId, String userId, [int minute = 0]) => TimeVote(
  optionId: optionId,
  userId: userId,
  createdAt: _created.add(Duration(minutes: minute)),
);

void main() {
  final early = _option('a', DateTime(2026, 12, 5, 10));
  final middle = _option('b', DateTime(2026, 12, 6, 10));
  final late = _option('c', DateTime(2026, 12, 7, 10));

  group('rankOptions', () {
    test('most votes first, voters in vote order', () {
      final ranked = rankOptions(
        [early, middle, late],
        [_vote('c', 'u2', 2), _vote('c', 'u1', 1), _vote('a', 'u3')],
      );
      expect(ranked.map((r) => r.option.id), ['c', 'a', 'b']);
      expect(ranked.first.voterIds, ['u1', 'u2']);
      expect(ranked.first.isLeader, isTrue);
      expect(ranked.skip(1).any((r) => r.isLeader), isFalse);
    });

    test('ties are broken by the earlier start', () {
      final ranked = rankOptions(
        [late, middle, early],
        [
          _vote('c', 'u1'),
          _vote('b', 'u1'),
          _vote('c', 'u2'),
          _vote('b', 'u2'),
        ],
      );
      expect(ranked.map((r) => r.option.id), ['b', 'c', 'a']);
      expect(ranked.first.isLeader, isTrue);
    });

    test('no votes: chronological and no leader', () {
      final ranked = rankOptions([late, early, middle], const []);
      expect(ranked.map((r) => r.option.id), ['a', 'b', 'c']);
      expect(ranked.any((r) => r.isLeader), isFalse);
      expect(ranked.every((r) => r.voteCount == 0), isTrue);
    });

    test('hasVoteFrom', () {
      final ranked = rankOptions([early], [_vote('a', 'u1')]);
      expect(ranked.single.hasVoteFrom('u1'), isTrue);
      expect(ranked.single.hasVoteFrom('u2'), isFalse);
    });
  });

  group('validateNewOption', () {
    final now = DateTime(2026, 11, 23, 10, 30);

    test('must be in the future (minute precision)', () {
      expect(
        PollRules.validateNewOption(
          DateTime(2026, 11, 23, 10, 29),
          [],
          now: now,
        ),
        TimeOptionError.inPast,
      );
      expect(
        PollRules.validateNewOption(
          DateTime(2026, 11, 23, 10, 30, 59),
          [],
          now: now,
        ),
        TimeOptionError.inPast,
      );
      expect(
        PollRules.validateNewOption(
          DateTime(2026, 11, 23, 10, 31),
          [],
          now: now,
        ),
        isNull,
      );
    });

    test('no duplicate at the same minute', () {
      expect(
        PollRules.validateNewOption(DateTime(2026, 12, 5, 10, 0, 40), [
          early,
        ], now: now),
        TimeOptionError.duplicate,
      );
      expect(
        PollRules.validateNewOption(DateTime(2026, 12, 5, 10, 1), [
          early,
        ], now: now),
        isNull,
      );
    });

    test('at most 10 options', () {
      final ten = [
        for (var i = 0; i < 10; i++)
          _option('o$i', DateTime(2026, 12, 1 + i, 10)),
      ];
      expect(
        PollRules.validateNewOption(
          DateTime(2026, 12, 20, 10),
          ten.take(9).toList(),
          now: now,
        ),
        isNull,
      );
      expect(
        PollRules.validateNewOption(DateTime(2026, 12, 20, 10), ten, now: now),
        TimeOptionError.tooMany,
      );
    });
  });

  test('TimeOption keeps minute precision', () {
    final option = _option('x', DateTime(2026, 12, 5, 10, 15, 42, 123));
    expect(option.startsAt, DateTime(2026, 12, 5, 10, 15));
  });
}
