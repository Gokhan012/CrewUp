import '../domain/time_option.dart';

/// Pure row -> model mapping for `time_options` and `time_votes`.
/// Timestamps arrive in UTC and become local.
abstract final class PollRows {
  static DateTime _time(Object? value) =>
      DateTime.parse(value as String).toLocal();

  static TimeOption option(Map<String, dynamic> row) => TimeOption(
    id: row['id'] as String,
    eventId: row['event_id'] as String,
    startsAt: _time(row['starts_at']),
    createdBy: row['created_by'] as String,
    createdAt: _time(row['created_at']),
  );

  static TimeVote vote(Map<String, dynamic> row) => TimeVote(
    optionId: row['option_id'] as String,
    userId: row['user_id'] as String,
    createdAt: _time(row['created_at']),
  );
}
