import 'package:etkinlik_organizatoru/app/router.dart';
import 'package:etkinlik_organizatoru/core/capabilities.dart';
import 'package:etkinlik_organizatoru/core/core_strings.dart';
import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/core/widgets/coming_soon_screen.dart';
import 'package:etkinlik_organizatoru/features/album/presentation/album_screen.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/event_detail_screen.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_providers.dart';
import 'package:etkinlik_organizatoru/features/expenses/presentation/expenses_providers.dart';
import 'package:etkinlik_organizatoru/features/expenses/presentation/expenses_screen.dart';
import 'package:etkinlik_organizatoru/features/highlights/presentation/calendar_screen.dart';
import 'package:etkinlik_organizatoru/features/highlights/presentation/highlights_providers.dart';
import 'package:etkinlik_organizatoru/features/highlights/presentation/my_balances_screen.dart';
import 'package:etkinlik_organizatoru/features/highlights/presentation/my_memories_screen.dart';
import 'package:etkinlik_organizatoru/features/highlights/presentation/my_tasks_screen.dart';
import 'package:etkinlik_organizatoru/features/highlights/presentation/pending_polls_screen.dart';
import 'package:etkinlik_organizatoru/features/memory_stories/presentation/memory_stories_screen.dart';
import 'package:etkinlik_organizatoru/features/poll/presentation/poll_screen.dart';
import 'package:etkinlik_organizatoru/features/tasks/presentation/tasks_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

// Seeded data for Ece (user-1), clock Monday 23 Nov 2026 10:00:
// event-1 (hers) on 27 Nov 11:00, event-3 on 3 Dec 19:30, event-2 (pending
// invite) and event-4 still voting, event-5 finished. Her tasks: task-1-1
// (open) and task-1-5 (done) in event-1, task-3-2 and task-3-3 in event-3,
// task-5-1 (done) in event-5.

Finder _tile(String id) => find.byKey(ValueKey('highlight-$id'));

ProviderContainer _container(WidgetTester t) =>
    ProviderScope.containerOf(t.element(find.byType(Navigator).first));

const _allTiles = {
  'calendar': CalendarScreen,
  'tasks': MyTasksScreen,
  'balances': MyBalancesScreen,
  'polls': PendingPollsScreen,
  'memories': MyMemoriesScreen,
};

void main() {
  testWidgets('fake mode: every tile opens its real screen', (tester) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    for (final MapEntry(key: id, value: type) in _allTiles.entries) {
      await tapVisible(tester, _tile(id));
      expect(find.byType(type), findsOneWidget, reason: id);
      expect(find.byType(ComingSoonScreen), findsNothing, reason: id);
      expect(find.text(CoreStrings.comingSoon), findsNothing, reason: id);
      // Opened inside the tabs: the bottom navigation stays.
      expect(
        find.byKey(const ValueKey('bottom-nav')),
        findsOneWidget,
        reason: id,
      );
      _container(tester).read(routerProvider).pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Supabase-mode flags hide the tiles without a backend', (
    tester,
  ) async {
    await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      overrides: [
        capabilitiesProvider.overrideWithValue(Capabilities.supabase7b),
      ],
    );
    // Events, poll and tasks are on Supabase.
    for (final id in ['calendar', 'tasks', 'polls']) {
      expect(_tile(id), findsOneWidget, reason: id);
    }
    // Expenses, album and memory stories are not yet: hidden, no "Yakında".
    for (final id in ['balances', 'memories']) {
      expect(_tile(id), findsNothing, reason: id);
    }
    await tapVisible(tester, _tile('tasks'));
    expect(find.byType(MyTasksScreen), findsOneWidget);
  });

  testWidgets('calendar: a tapped day lists its events; voting below', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await tapVisible(tester, _tile('calendar'));

    expect(find.text('Kasım 2026'), findsOneWidget);
    expect(find.text('23 Kasım, Pazartesi'), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar-dot-2026-11-27')), findsOne);
    expect(find.byKey(const ValueKey('calendar-voted-event-2')), findsOne);
    expect(find.byKey(const ValueKey('calendar-voted-event-4')), findsOne);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('calendar-day-2026-11-27')),
    );
    expect(find.text('27 Kasım, Cuma'), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar-day-event-1')), findsOne);

    await tapVisible(tester, find.byKey(const ValueKey('calendar-next')));
    expect(find.text('Aralık 2026'), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar-dot-2026-12-3')), findsOne);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('calendar-day-2026-12-3')),
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey('calendar-day-event-3')),
    );
    expect(find.byType(EventDetailScreen), findsOneWidget);
  });

  testWidgets('my tasks: grouped by event; the toggle saves', (tester) async {
    final backend = await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await tapVisible(tester, _tile('tasks'));

    for (final id in ['event-1', 'event-3', 'event-5']) {
      expect(find.byKey(ValueKey('my-tasks-$id')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('my-tasks-event-2')), findsNothing);
    // Mert's task in event-1 is not listed.
    expect(find.byKey(const ValueKey('my-task-task-1-7')), findsNothing);

    await tapVisible(tester, find.byKey(const ValueKey('my-task-task-1-1')));
    final tasks = await tester.runAsync(
      () => backend.tasks.watchTasks('event-1').first,
    );
    expect(tasks!.firstWhere((t) => t.id == 'task-1-1').done, isTrue);
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('my-task-task-1-1')),
          )
          .value,
      isTrue,
    );

    await tapVisible(
      tester,
      find.descendant(
        of: find.byKey(const ValueKey('my-tasks-event-1')),
        matching: find.byType(TextButton),
      ),
    );
    expect(find.byType(TasksScreen), findsOneWidget);
  });

  testWidgets('balances: per event, adding up to the event balances', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await tapVisible(tester, _tile('balances'));

    final container = _container(tester);
    final all = container.read(myBalancesProvider).requireValue;
    expect(all.events, isNotEmpty);
    var sum = Money.zero;
    for (final e in all.events) {
      final balances = container.read(eventBalancesProvider(e.event.id))!;
      expect(
        balances.values.fold(Money.zero, (a, b) => a + b),
        Money.zero,
        reason: e.event.id,
      );
      expect(balances['user-1'], e.balance, reason: e.event.id);
      sum += e.balance;
      expect(find.byKey(ValueKey('balance-${e.event.id}')), findsOneWidget);
    }
    expect(all.net, sum);
    expect(all.net, all.owedToMe - all.iOwe);

    await tapVisible(
      tester,
      find.byKey(ValueKey('balance-${all.events.first.event.id}')),
    );
    expect(find.byType(ExpensesScreen), findsOneWidget);
  });

  testWidgets('polls: only open polls without my vote', (tester) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await tapVisible(tester, _tile('polls'));
    // event-4: Ece already voted; event-1 and event-3 are decided.
    expect(find.byKey(const ValueKey('pending-poll-event-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('pending-poll-event-4')), findsNothing);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('pending-poll-event-2')),
    );
    expect(find.byType(PollScreen), findsOneWidget);
  });

  testWidgets('memories: finished events with stories and album', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await tapVisible(tester, _tile('memories'));
    expect(find.byKey(const ValueKey('memory-event-5')), findsOneWidget);
    expect(find.byKey(const ValueKey('memory-event-1')), findsNothing);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('memory-album-event-5')),
    );
    expect(find.byType(AlbumScreen), findsOneWidget);
    _container(tester).read(routerProvider).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('memory-stories-event-5')));
    await pumpFrames(tester);
    expect(find.byType(MemoryStoriesScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a hidden tile\'s route shows "Yakında" in Supabase mode', (
    tester,
  ) async {
    await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      overrides: [
        capabilitiesProvider.overrideWithValue(Capabilities.supabase7b),
        // The screen never reads expenses then.
        myEventsProvider.overrideWith((ref) => Stream.value(const [])),
      ],
    );
    await pushRoute(tester, '/my-balances');
    expect(find.byType(ComingSoonScreen), findsOneWidget);
  });
}
