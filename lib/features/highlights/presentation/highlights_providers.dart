import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event_member.dart';
import '../../events/presentation/events_providers.dart';
import '../../expenses/presentation/expenses_providers.dart';
import '../../poll/presentation/poll_providers.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../domain/my_balances.dart';
import '../domain/my_tasks.dart';
import '../domain/pending_polls.dart';

AsyncValue<Map<String, T>> _perEvent<T>(
  Iterable<String> ids,
  AsyncValue<T> Function(String id) read,
) {
  final values = <String, T>{};
  var loading = false;
  for (final id in ids) {
    final value = read(id);
    if (value.hasError && !value.hasValue) {
      return AsyncError(value.error!, value.stackTrace ?? StackTrace.empty);
    }
    if (value.hasValue) {
      values[id] = value.requireValue;
    } else {
      loading = true;
    }
  }
  return loading ? const AsyncLoading() : AsyncData(values);
}

AsyncValue<R> _withMyEvents<R>(
  Ref ref,
  AsyncValue<R> Function(List<MyEvent> events, String userId) build,
) {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  final events = ref.watch(myEventsProvider);
  if (events.hasError && !events.hasValue) {
    return AsyncError(events.error!, events.stackTrace ?? StackTrace.empty);
  }
  if (!events.hasValue || userId == null) return const AsyncLoading();
  return build(events.requireValue, userId);
}

final myTasksProvider = Provider.autoDispose<AsyncValue<List<EventTasks>>>(
  (ref) => _withMyEvents(ref, (events, userId) {
    final tasks = _perEvent([
      for (final e in events) e.event.id,
    ], (id) => ref.watch(tasksProvider(id)));
    return tasks.whenData(
      (byEvent) =>
          myTasksByEvent(events: events, tasksByEvent: byEvent, userId: userId),
    );
  }),
);

final pendingPollsProvider =
    Provider.autoDispose<AsyncValue<List<PendingPoll>>>(
      (ref) => _withMyEvents(ref, (events, userId) {
        final now = ref.watch(clockProvider)();
        final ids = [
          for (final e in events)
            if (hasOpenPoll(e, now)) e.event.id,
        ];
        final options = _perEvent(
          ids,
          (id) => ref.watch(pollOptionsProvider(id)),
        );
        final votes = _perEvent(ids, (id) => ref.watch(pollVotesProvider(id)));
        for (final v in [options, votes]) {
          if (v.hasError) return AsyncError(v.error!, v.stackTrace!);
        }
        if (!options.hasValue || !votes.hasValue) return const AsyncLoading();
        return AsyncData(
          pendingPolls(
            events: events,
            pollsByEvent: {
              for (final id in ids)
                id: (options.requireValue[id]!, votes.requireValue[id]!),
            },
            userId: userId,
            now: now,
          ),
        );
      }),
    );

final myBalancesProvider = Provider.autoDispose<AsyncValue<MyBalances>>(
  (ref) => _withMyEvents(ref, (events, userId) {
    final ids = [
      for (final e in events)
        if (e.membership.rsvp != Rsvp.pending) e.event.id,
    ];
    final members = _perEvent(ids, (id) => ref.watch(eventMembersProvider(id)));
    final expenses = _perEvent(ids, (id) => ref.watch(expensesProvider(id)));
    final settlements = _perEvent(
      ids,
      (id) => ref.watch(settlementsProvider(id)),
    );
    for (final v in [members, expenses, settlements]) {
      if (v.hasError) return AsyncError(v.error!, v.stackTrace!);
    }
    if (!members.hasValue || !expenses.hasValue || !settlements.hasValue) {
      return const AsyncLoading();
    }
    return AsyncData(
      myBalances(
        events: events,
        moneyByEvent: {
          for (final id in ids)
            id: EventMoney(
              memberIds: [for (final m in members.requireValue[id]!) m.userId],
              expenses: expenses.requireValue[id]!,
              settlements: settlements.requireValue[id]!,
            ),
        },
        userId: userId,
      ),
    );
  }),
);
