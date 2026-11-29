import 'time_option.dart';

/// An option with its votes and rank.
class RankedOption {
  const RankedOption({
    required this.option,
    required this.voterIds,
    required this.isLeader,
  });

  final TimeOption option;

  /// Users who voted for this option, in vote order.
  final List<String> voterIds;

  /// Top of the ranking with at least one vote ("Önde").
  final bool isLeader;

  int get voteCount => voterIds.length;

  bool hasVoteFrom(String userId) => voterIds.contains(userId);
}

/// Approval voting: most votes first, ties broken by the earlier start.
/// The first option is the leader if it has any votes.
List<RankedOption> rankOptions(List<TimeOption> options, List<TimeVote> votes) {
  final sortedVotes = [...votes]
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  final voters = {
    for (final option in options)
      option.id: [
        for (final vote in sortedVotes)
          if (vote.optionId == option.id) vote.userId,
      ],
  };
  final sorted = [...options]
    ..sort((a, b) {
      final byVotes = voters[b.id]!.length.compareTo(voters[a.id]!.length);
      if (byVotes != 0) return byVotes;
      final byTime = a.startsAt.compareTo(b.startsAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
  return [
    for (final (i, option) in sorted.indexed)
      RankedOption(
        option: option,
        voterIds: voters[option.id]!,
        isLeader: i == 0 && voters[option.id]!.isNotEmpty,
      ),
  ];
}

enum TimeOptionError { inPast, duplicate, tooMany }

abstract final class PollRules {
  static const maxOptions = 10;

  /// Checks a new option against the event's [existing] options.
  static TimeOptionError? validateNewOption(
    DateTime startsAt,
    List<TimeOption> existing, {
    required DateTime now,
  }) {
    final minute = TimeOption.toMinute(startsAt);
    if (!minute.isAfter(now)) return TimeOptionError.inPast;
    if (existing.any((o) => o.startsAt == minute)) {
      return TimeOptionError.duplicate;
    }
    if (existing.length >= maxOptions) return TimeOptionError.tooMany;
    return null;
  }
}
