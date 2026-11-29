import 'dart:async';

import '../../../core/watch_changes.dart';
import '../../events/data/fake_event_repository.dart';
import '../../events/domain/event.dart';
import '../../notifications/domain/app_notification.dart';
import '../../notifications/domain/notification_recipients.dart';
import '../domain/poll.dart';
import '../domain/poll_failure.dart';
import '../domain/time_option.dart';
import 'fake_poll_seed.dart';
import 'poll_repository.dart';

/// In-memory [PollRepository] that enforces the same rules as the backend.
/// Reads events, memberships and the clock from [events] and writes the
/// chosen time back to it, like the backend does on the events table.
class FakePollRepository implements PollRepository {
  FakePollRepository({
    required this.events,
    this.delay = const Duration(milliseconds: 300),
    bool seed = true,
  }) {
    if (seed) {
      final data = fakeSeedPoll(events.findEvent, events.now());
      _options.addAll(data.options);
      _votes.addAll(data.votes);
    }
    // Leaving removes the member's votes (leave_event in 0004_tasks.sql).
    events.addLeaveListener((eventId, userId) {
      final ids = {
        for (final o in _options.where((o) => o.eventId == eventId)) o.id,
      };
      _votes.removeWhere((v) => v.userId == userId && ids.contains(v.optionId));
      // A disposed repository may still be registered.
      if (!_changes.isClosed) _notify();
    });
  }

  final FakeEventRepository events;

  /// Artificial latency on every write, so loading states are visible.
  final Duration delay;

  final List<TimeOption> _options = [];
  final List<TimeVote> _votes = [];
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  @override
  Stream<List<TimeOption>> watchOptions(String eventId) => _watch(
    () =>
        _options.where((o) => o.eventId == eventId).toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
  );

  @override
  Stream<List<TimeVote>> watchVotes(String eventId) => _watch(() {
    final ids = {
      for (final o in _options.where((o) => o.eventId == eventId)) o.id,
    };
    return _votes.where((v) => ids.contains(v.optionId)).toList();
  });

  @override
  Future<TimeOption> addOption(
    String eventId,
    DateTime startsAt, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final event = _openEventOwnedBy(eventId, userId);
    final error = PollRules.validateNewOption(
      startsAt,
      _options.where((o) => o.eventId == event.id).toList(),
      now: events.now(),
    );
    if (error != null) throw InvalidTimeOption(error);
    final option = TimeOption(
      id: 'new-option-${_nextId++}',
      eventId: eventId,
      startsAt: startsAt,
      createdBy: userId,
      createdAt: events.now(),
    );
    _options.add(option);
    _notify();
    return option;
  }

  @override
  Future<void> deleteOption(String optionId, {required String userId}) async {
    await Future<void>.delayed(delay);
    final option = _option(optionId);
    _openEventOwnedBy(option.eventId, userId);
    _options.remove(option);
    _votes.removeWhere((v) => v.optionId == optionId);
    _notify();
  }

  @override
  Future<void> toggleVote(String optionId, {required String userId}) async {
    await Future<void>.delayed(delay);
    final option = _option(optionId);
    final event = _event(option.eventId);
    if (events.findMembership(event.id, userId) == null) {
      throw const PollMembersOnly();
    }
    if (event.chosenOptionId != null) throw const PollClosed();
    final removed = _votes.length;
    _votes.removeWhere((v) => v.optionId == optionId && v.userId == userId);
    if (_votes.length == removed) {
      _votes.add(
        TimeVote(optionId: optionId, userId: userId, createdAt: events.now()),
      );
    }
    _notify();
  }

  @override
  Future<void> chooseOption(
    String eventId,
    String optionId, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    _openEventOwnedBy(eventId, userId);
    final option = _option(optionId);
    if (option.eventId != eventId) throw const PollItemNotFound();
    events.setChosenOption(eventId, optionId: option.id, time: option.startsAt);
    _notify();
    events.notify(
      NotificationType.timeChosen,
      eventId,
      userId,
      NotificationRecipients.timeChanged(events.membersOf(eventId), userId),
      {NotificationParams.time: option.startsAt.toIso8601String()},
    );
  }

  @override
  Future<void> clearChoice(String eventId, {required String userId}) async {
    await Future<void>.delayed(delay);
    final event = _event(eventId);
    if (!event.isOwnedBy(userId)) throw const PollOwnerOnly();
    events.setChosenOption(eventId);
    _notify();
    if (event.chosenOptionId != null) {
      events.notify(
        NotificationType.timeCleared,
        eventId,
        userId,
        NotificationRecipients.timeChanged(events.membersOf(eventId), userId),
      );
    }
  }

  void dispose() => _changes.close();

  // --- helpers ---

  /// Emits [read]'s current value on listen and after every change.
  Stream<T> _watch<T>(T Function() read) =>
      watchChanges([_changes.stream], read);

  void _notify() => _changes.add(null);

  Event _event(String eventId) =>
      events.findEvent(eventId) ?? (throw const PollItemNotFound());

  TimeOption _option(String optionId) {
    for (final option in _options) {
      if (option.id == optionId) return option;
    }
    throw const PollItemNotFound();
  }

  Event _openEventOwnedBy(String eventId, String userId) {
    final event = _event(eventId);
    if (!event.isOwnedBy(userId)) throw const PollOwnerOnly();
    if (event.chosenOptionId != null) throw const PollClosed();
    return event;
  }
}
