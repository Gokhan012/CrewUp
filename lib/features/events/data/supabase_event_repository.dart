import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/supabase_realtime.dart';
import '../domain/event.dart';
import '../domain/event_draft.dart';
import '../domain/event_failure.dart';
import '../domain/event_member.dart';
import '../domain/invite_code.dart';
import 'event_repository.dart';
import 'event_rows.dart';
import 'supabase_event_errors.dart';

/// [EventRepository] on Supabase: functions for create, join, preview and
/// leave (0002_events.sql), RLS-checked selects and updates for the rest.
/// Not here (yet): the balance check on leaving comes in 7c inside
/// leave_event; the fake's in-memory leave hook has no counterpart.
class SupabaseEventRepository implements EventRepository {
  SupabaseEventRepository(this._client);

  final SupabaseClient _client;

  /// Runs [action]; logs and maps any error. [operation] names it in the
  /// log, e.g. `events.create`.
  Future<T> _guard<T>(String operation, Future<T> Function() action) async {
    try {
      return await action();
    } catch (error, stack) {
      AppLogger.error('EVENTS', operation, error, stack);
      throw mapEventError(error);
    }
  }

  void _validate(EventDraft draft) {
    final errors = draft.validate();
    if (errors.isNotEmpty) throw InvalidEventInput(errors);
  }

  /// My events come from my event_members rows: a stream on events alone
  /// would not notice that I joined one (only a member row changes).
  @override
  Stream<List<MyEvent>> watchMyEvents(String userId) => realtimeQuery(
    client: _client,
    name: 'my-events',
    fetch: () => _guard('events.watchMine', () async {
      final rows = await _client
          .from('event_members')
          .select('*, events(*)')
          .eq('user_id', userId);
      return [
        for (final row in rows)
          if (row['events'] case final Map<String, dynamic> event)
            MyEvent(EventRows.event(event), EventRows.member(row)),
      ];
    }),
    listen: (channel, refresh) => channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'event_members',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) => refresh(),
        )
        // RLS lets through only changes of events I can see.
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'events',
          callback: (_) => refresh(),
        ),
  );

  @override
  Stream<Event?> watchEvent(String eventId) => realtimeQuery(
    client: _client,
    name: 'event-$eventId',
    fetch: () => _guard('events.watch', () => _event(eventId)),
    listen: (channel, refresh) => channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'events',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'id',
        value: eventId,
      ),
      callback: (_) => refresh(),
    ),
  );

  @override
  Stream<List<EventMember>> watchMembers(String eventId) => realtimeQuery(
    client: _client,
    name: 'members-$eventId',
    fetch: () => _guard('events.watchMembers', () async {
      final rows = await _client
          .from('event_members')
          .select()
          .eq('event_id', eventId)
          .order('joined_at');
      return [for (final row in rows) EventRows.member(row)];
    }),
    listen: (channel, refresh) => channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'event_members',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'event_id',
        value: eventId,
      ),
      callback: (_) => refresh(),
    ),
  );

  Future<Event?> _event(String eventId) async {
    final row = await _client
        .from('events')
        .select()
        .eq('id', eventId)
        .maybeSingle();
    return row == null ? null : EventRows.event(row);
  }

  /// The event if I own it; clear failures before RLS silently filters.
  Future<Event> _ownedEvent(String eventId, String userId) async {
    final event = await _event(eventId);
    if (event == null) throw const EventNotFound();
    if (!event.isOwnedBy(userId)) throw const NotEventOwner();
    return event;
  }

  @override
  Future<Event> createEvent(EventDraft draft, {required String userId}) =>
      _guard('events.create', () async {
        _validate(draft);
        final row = await _client.rpc(
          'create_event',
          params: EventRows.createParams(draft),
        );
        return EventRows.event(row as Map<String, dynamic>);
      });

  @override
  Future<Event> updateEvent(
    String eventId,
    EventDraft draft, {
    required String userId,
  }) => _guard('events.update', () async {
    await _ownedEvent(eventId, userId);
    _validate(draft);
    final row = await _client
        .from('events')
        .update(EventRows.updateValues(draft))
        .eq('id', eventId)
        .select()
        .single();
    return EventRows.event(row);
  });

  @override
  Future<void> deleteEvent(String eventId, {required String userId}) =>
      _guard('events.delete', () async {
        await _ownedEvent(eventId, userId);
        await _client.from('events').delete().eq('id', eventId);
      });

  @override
  Future<Event> setFinished(
    String eventId, {
    required bool finished,
    required String userId,
  }) => _guard('events.setFinished', () async {
    await _ownedEvent(eventId, userId);
    final row = await _client
        .from('events')
        .update({
          'finished_at': finished
              ? DateTime.now().toUtc().toIso8601String()
              : null,
        })
        .eq('id', eventId)
        .select()
        .single();
    return EventRows.event(row);
  });

  @override
  Future<EventInvitePreview> findByInviteCode(String code) =>
      _guard('events.findByCode', () async {
        final rows = await _client.rpc(
          'get_event_preview_by_code',
          params: {'p_code': InviteCode.normalize(code)},
        );
        final list = rows as List<dynamic>;
        if (list.isEmpty) throw const EventNotFound();
        return EventRows.preview(list.first as Map<String, dynamic>);
      });

  @override
  Future<EventMember> joinByCode(String code, {required String userId}) =>
      _guard('events.joinByCode', () async {
        final eventId = await _client.rpc(
          'join_event_by_code',
          params: {'p_code': InviteCode.normalize(code)},
        );
        final row = await _client
            .from('event_members')
            .select()
            .eq('event_id', eventId as String)
            .eq('user_id', userId)
            .single();
        return EventRows.member(row);
      });

  @override
  Future<void> setRsvp(String eventId, Rsvp rsvp, {required String userId}) =>
      _guard('events.setRsvp', () async {
        final rows = await _client
            .from('event_members')
            .update({'rsvp': rsvp.name})
            .eq('event_id', eventId)
            .eq('user_id', userId)
            .select();
        if (rows.isEmpty) throw const NotEventMember();
      });

  @override
  Future<void> leaveEvent(String eventId, {required String userId}) =>
      _guard('events.leave', () async {
        await _client.rpc('leave_event', params: {'p_event_id': eventId});
      });
}
