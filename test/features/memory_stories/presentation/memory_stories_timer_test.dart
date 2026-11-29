import 'package:etkinlik_organizatoru/app/router.dart';
import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/event_detail_screen.dart';
import 'package:etkinlik_organizatoru/features/memory_stories/presentation/memory_stories_screen.dart';
import 'package:etkinlik_organizatoru/features/memory_stories/presentation/memory_stories_strings.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

// The story timer of the memory stories, with fake time only (tester.pump(Duration)).
// Ev Partisi (event-5) has 7 cards. Never pumpAndSettle while the viewer
// is open: the timer keeps scheduling frames until the last card.

const _slide = MemoryStoriesScreen.slideDuration;

Finder _card(int i) => find.byKey(ValueKey('story-card-$i'));

/// The card on screen once the transition is over.
int _current(WidgetTester tester) {
  for (var i = 0; i < 7; i++) {
    if (_card(i).evaluate().isNotEmpty) return i;
  }
  return -1;
}

/// Moves fake time forward by [d] in 100 ms frames, like a real device.
Future<void> _advance(WidgetTester tester, Duration d) => pumpFrames(
  tester,
  frames: d.inMilliseconds ~/ 100,
  step: const Duration(milliseconds: 100),
);

/// Finishes the card transition (it is shorter than this).
Future<void> _transition(WidgetTester tester) =>
    pumpFrames(tester, frames: 6, step: const Duration(milliseconds: 100));

Future<void> _openMemoryStories(WidgetTester tester) async {
  await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
  await pushRoute(tester, AppRoutes.event('event-5'));
  ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
      .read(routerProvider)
      .push(AppRoutes.eventMemoryStories('event-5'));
  // Route transition, then the first frame with the cards starts the timer.
  await _transition(tester);
  expect(_current(tester), 0);
}

Offset _right(WidgetTester tester) {
  final rect = tester.getRect(find.byType(MemoryStoriesScreen));
  return Offset(rect.left + rect.width * 0.85, rect.center.dy);
}

Offset _left(WidgetTester tester) {
  final rect = tester.getRect(find.byType(MemoryStoriesScreen));
  return Offset(rect.left + rect.width * 0.1, rect.center.dy);
}

/// The value of the current story's progress bar.
double _progress(WidgetTester tester, int index) => tester
    .widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
    .elementAt(index)
    .value!;

void main() {
  testWidgets('auto-advance: each card after the slide duration', (
    tester,
  ) async {
    await _openMemoryStories(tester);
    await _advance(tester, _slide - const Duration(milliseconds: 600));
    expect(_current(tester), 0);
    await _advance(tester, const Duration(milliseconds: 300));
    await _transition(tester);
    expect(_current(tester), 1);
    // Finished bars are full, the next ones empty, the current one fills.
    expect(_progress(tester, 0), 1);
    expect(_progress(tester, 2), 0);
    expect(_progress(tester, 1), inExclusiveRange(0, 0.3));

    await _advance(tester, _slide);
    await _transition(tester);
    expect(_current(tester), 2);
  });

  testWidgets('tap right = next, tap left = previous (restarted)', (
    tester,
  ) async {
    await _openMemoryStories(tester);
    await tester.tapAt(_right(tester));
    await _transition(tester);
    expect(_current(tester), 1);
    await tester.tapAt(_right(tester));
    await _transition(tester);
    expect(_current(tester), 2);

    await _advance(tester, _slide * 0.5);
    await tester.tapAt(_left(tester));
    await _transition(tester);
    expect(_current(tester), 1);
    expect(_progress(tester, 1), lessThan(0.3));
  });

  testWidgets('press and hold pauses, release resumes', (tester) async {
    await _openMemoryStories(tester);
    final gesture = await tester.startGesture(_right(tester));
    // Long-press recognized.
    await _advance(tester, const Duration(milliseconds: 600));
    final held = _progress(tester, 0);
    await _advance(tester, _slide * 3);
    expect(_current(tester), 0);
    expect(_progress(tester, 0), held);

    await gesture.up();
    await _advance(tester, _slide);
    await _transition(tester);
    expect(_current(tester), 1);
  });

  testWidgets('pauses in the background, resumes in the foreground', (
    tester,
  ) async {
    await _openMemoryStories(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await _advance(tester, _slide * 3);
    expect(_current(tester), 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _advance(tester, _slide);
    await _transition(tester);
    expect(_current(tester), 1);
  });

  testWidgets('closes after the last card; no timer is left running', (
    tester,
  ) async {
    await _openMemoryStories(tester);
    for (var i = 0; i < 6; i++) {
      await tester.tapAt(_right(tester));
      await _transition(tester);
    }
    expect(_current(tester), 6);

    await _advance(tester, _slide);
    await pumpFrames(tester);
    expect(find.byType(MemoryStoriesScreen), findsNothing);
    expect(find.byType(EventDetailScreen), findsOneWidget);

    // Nothing keeps ticking once the viewer is gone.
    await pumpFrames(tester);
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('swipe down closes', (tester) async {
    await _openMemoryStories(tester);
    await tester.flingFrom(_right(tester), const Offset(0, 400), 1500);
    await pumpFrames(tester);
    expect(find.byType(MemoryStoriesScreen), findsNothing);
    expect(find.text(MemoryStoriesStrings.watch), findsOneWidget);
  });
}
