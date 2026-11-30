import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/core/motion.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/event_detail_screen.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_screen.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_strings.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_shell.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

// Navigation feel (step 8c): tabs keep their state, pops don't rebuild
// the page below, nothing keeps animating afterwards.

/// Ece with enough events for the events list to scroll.
Future<TestBackend> _manyEvents(WidgetTester tester) async {
  final backend = TestBackend();
  await tester.runAsync(() async {
    final ece = backend.store.byEmail('ece@ornek.com')!.user;
    for (var i = 1; i <= 12; i++) {
      await backend.events.createEvent(
        EventDraft(title: 'Buluşma $i', category: EventCategory.other),
        userId: ece.id,
      );
    }
  });
  return pumpTestApp(tester, backend: backend, signedInAs: 'ece@ornek.com');
}

ScrollPosition _eventsScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byKey(const PageStorageKey('events-list')),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

/// The Android back button / back gesture, as the system sends it.
Future<void> _systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
}

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('switching tabs keeps the scroll position of the old tab', (
    tester,
  ) async {
    await _manyEvents(tester);
    await _tapTab(tester, HomeStrings.navEvents);
    await tester.drag(
      find.byKey(const PageStorageKey('events-list')),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    final offset = _eventsScroll(tester).pixels;
    expect(offset, greaterThan(100));

    await _tapTab(tester, HomeStrings.navHome);
    expect(find.byType(EventsScreen), findsNothing);
    await _tapTab(tester, HomeStrings.navEvents);
    expect(_eventsScroll(tester).pixels, offset);
  });

  testWidgets('the tab state survives a tab switch (no rebuild)', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await _tapTab(tester, HomeStrings.navEvents);
    final state = tester.state(find.byType(EventsScreen));
    await _tapTab(tester, HomeStrings.navFriends);
    await _tapTab(tester, HomeStrings.navEvents);
    expect(tester.state(find.byType(EventsScreen)), same(state));
  });

  testWidgets('pop returns to the previous page without rebuilding it', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await _tapTab(tester, HomeStrings.navEvents);
    await tapVisible(
      tester,
      find.widgetWithText(ChoiceChip, EventsStrings.filterOwned),
    );
    final state = tester.state(find.byType(EventsScreen));

    await tapVisible(tester, find.text('Belgrad Ormanı Pikniği'));
    expect(find.byType(EventDetailScreen), findsOneWidget);
    await _systemBack(tester);
    await tester.pumpAndSettle();

    expect(find.byType(EventDetailScreen), findsNothing);
    expect(tester.state(find.byType(EventsScreen)), same(state));
    final owned = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, EventsStrings.filterOwned),
    );
    expect(owned.selected, isTrue);
  });

  testWidgets('no timers or animations are left after navigating around', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await pushRoute(tester, AppRoutes.event('event-1'));
    await pushRoute(tester, AppRoutes.eventTasks('event-1'));
    await _systemBack(tester);
    await tester.pumpAndSettle();
    await _systemBack(tester);
    await tester.pumpAndSettle();
    await _tapTab(tester, HomeStrings.navEvents);
    await _tapTab(tester, HomeStrings.navCreate);
    await _tapTab(tester, HomeStrings.navHome);

    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('the page below a push slides a little and comes back', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    double shellX() => tester.getTopLeft(find.byType(HomeShell)).dx;
    expect(shellX(), 0);

    await pushRouteNoSettle(tester, AppRoutes.event('event-1'));
    await tester.pump();
    await tester.pump(Motion.medium * 0.5);
    // Moving left, by at most the covered shift.
    expect(shellX(), lessThan(0));
    expect(shellX(), greaterThanOrEqualTo(-MotionPage.coveredShift * 360));
    await tester.pumpAndSettle();

    await _systemBack(tester);
    await tester.pumpAndSettle();
    expect(shellX(), 0);
  });

  testWidgets('event cards fly their badge to the detail; tags are unique', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    final tags = [
      for (final hero in tester.widgetList<Hero>(find.byType(Hero))) hero.tag,
    ];
    expect(tags.toSet().length, tags.length);
    expect(tags, contains('event-card-home-event-1'));

    final card = find.text('Belgrad Ormanı Pikniği');
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    // The router builds the new page on the next frame.
    await tester.pump();
    await tester.pump();
    // On its first frame the detail is still loading, but it already has
    // the header badge with the same tag (from the cached list), so the
    // flight has a destination.
    final detailHero = find.descendant(
      of: find.byType(EventDetailScreen),
      matching: find.byWidgetPredicate(
        (w) => w is Hero && w.tag == 'event-card-home-event-1',
      ),
    );
    expect(detailHero, findsOneWidget);
    await tester.pumpAndSettle();
    expect(
      tester.widget<EventDetailScreen>(find.byType(EventDetailScreen)).heroTag,
      'event-card-home-event-1',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('bottom sheets cover the bottom navigation', (tester) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await _tapTab(tester, HomeStrings.navFriends);
    await tapVisible(tester, find.byKey(const ValueKey('friends-add')));
    final sheetNavigator = Navigator.of(
      tester.element(find.byType(BottomSheet)),
    );
    final rootNavigator = Navigator.of(
      tester.element(find.byType(HomeShell)),
      rootNavigator: true,
    );
    expect(sheetNavigator, same(rootNavigator));
  });
}
