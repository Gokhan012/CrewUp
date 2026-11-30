import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/supabase_realtime.dart';
import '../domain/poll.dart';
import '../domain/poll_failure.dart';
import '../domain/time_option.dart';
import 'poll_repository.dart';
import 'poll_rows.dart';
import 'supabase_poll_errors.dart';

class SupabasePollRepository implements PollRepository {
  SupabasePollRepository(this._client);

  final SupabaseClient _client;

  Future<T> _guard<T>(String operation, Future<T> Function() action) async {
    try {
      return await action();
    } catch (error, stack) {
      AppLogger.error('POLL', operation, error, stack);
      throw mapPollError(error);
    }
  }

  RealtimeChannel Function(RealtimeChannel, void Function()) _listen(
    String eventId,
    String table,
  ) =>
      (channel, refresh) => channel
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'event_id',
              value: eventId,
            ),
            callback: (_) => refresh(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'events',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'id',
              value: eventId,
            ),
            callback: (_) => refresh(),
          );

  Future<List<TimeOption>> _options(String eventId) async {
    final rows = await _client
        .from('time_options')
        .select()
        .eq('event_id', eventId)
        .order('created_at')
        .order('id');
    return [for (final row in rows) PollRows.option(row)];
  }

  @override
  Stream<List<TimeOption>> watchOptions(String eventId) => realtimeQuery(
    client: _client,
    name: 'poll-options-$eventId',
    fetch: () => _guard('poll.watchOptions', () => _options(eventId)),
    listen: _listen(eventId, 'time_options'),
  );

  @override
  Stream<List<TimeVote>> watchVotes(String eventId) => realtimeQuery(
    client: _client,
    name: 'poll-votes-$eventId',
    fetch: () => _guard('poll.watchVotes', () async {
      final rows = await _client
          .from('time_votes')
          .select('option_id, user_id, created_at')
          .eq('event_id', eventId);
      return [for (final row in rows) PollRows.vote(row)];
    }),
    listen: _listen(eventId, 'time_votes'),
  );

  @override
  Future<TimeOption> addOption(
    String eventId,
    DateTime startsAt, {
    required String userId,
  }) => _guard('poll.addOption', () async {
    final event = await _client
        .from('events')
        .select('owner_id, chosen_option_id')
        .eq('id', eventId)
        .maybeSingle();
    if (event == null) throw const PollItemNotFound();
    if (event['owner_id'] != userId) throw const PollOwnerOnly();
    if (event['chosen_option_id'] != null) throw const PollClosed();
    final error = PollRules.validateNewOption(
      startsAt,
      await _options(eventId),
      now: DateTime.now(),
    );
    if (error != null) throw InvalidTimeOption(error);
    final row = await _client.rpc(
      'add_time_option',
      params: {
        'p_event_id': eventId,
        'p_starts_at': TimeOption.toMinute(startsAt).toUtc().toIso8601String(),
      },
    );
    return PollRows.option(row as Map<String, dynamic>);
  });

  @override
  Future<void> deleteOption(String optionId, {required String userId}) =>
      _guard('poll.deleteOption', () async {
        await _client.rpc(
          'remove_time_option',
          params: {'p_option_id': optionId},
        );
      });

  @override
  Future<void> toggleVote(String optionId, {required String userId}) => _guard(
    'poll.toggleVote',
    () async {
      await _client.rpc('toggle_time_vote', params: {'p_option_id': optionId});
    },
  );

  @override
  Future<void> chooseOption(
    String eventId,
    String optionId, {
    required String userId,
  }) => _guard('poll.choose', () async {
    await _client.rpc(
      'choose_time_option',
      params: {'p_event_id': eventId, 'p_option_id': optionId},
    );
  });

  @override
  Future<void> clearChoice(String eventId, {required String userId}) =>
      _guard('poll.clearChoice', () async {
        await _client.rpc('clear_chosen_time', params: {'p_event_id': eventId});
      });
}
