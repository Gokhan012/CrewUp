import 'dart:async';

import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/core/core_strings.dart';
import 'package:etkinlik_organizatoru/features/album/presentation/album_providers.dart';
import 'package:etkinlik_organizatoru/features/album/presentation/album_strings.dart';
import 'package:etkinlik_organizatoru/features/album/presentation/photo_viewer_screen.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_strings.dart';
import 'package:etkinlik_organizatoru/features/expenses/presentation/expenses_providers.dart';
import 'package:etkinlik_organizatoru/features/expenses/presentation/expenses_strings.dart';
import 'package:etkinlik_organizatoru/features/memory_stories/presentation/memory_stories_strings.dart';
import 'package:etkinlik_organizatoru/features/tasks/presentation/tasks_providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

// Each screen that used to show endless loading or a blank page when a
// provider failed: now an error with "Tekrar dene", and the retry
// rebuilds the provider. The failure is a StateError, which Riverpod does
// not retry on its own, so only the button can bring the data back.

/// The first listen fails; later ones get the real data.
class _FailFirst {
  int calls = 0;

  Stream<T> stream<T>(Stream<T> Function() real) =>
      ++calls == 1 ? Stream.error(StateError('offline')) : real();
}

Future<void> _tapRetry(WidgetTester tester) async {
  await tester.ensureVisible(find.text(CoreStrings.retry));
  await pumpFrames(tester, frames: 2);
  await tester.tap(find.text(CoreStrings.retry));
  await pumpFrames(tester);
}

void main() {
  testWidgets('summary: a failing source shows the error; retry reloads', (
    tester,
  ) async {
    final fail = _FailFirst();
    late TestBackend backend;
    backend = await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      overrides: [
        tasksProvider.overrideWith(
          (ref, id) => fail.stream(() => backend.tasks.watchTasks(id)),
        ),
      ],
    );
    await pushRouteNoSettle(tester, AppRoutes.eventSummary('event-5'));
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('summary-error')), findsOneWidget);
    expect(find.text(EventsStrings.loadError), findsOneWidget);

    await _tapRetry(tester);
    expect(fail.calls, 2);
    expect(find.byKey(const ValueKey('summary-error')), findsNothing);
    expect(find.text('Ev Partisi'), findsWidgets);
  });

  testWidgets('Tüm Anılar: failing photos show the error; retry reloads', (
    tester,
  ) async {
    final fail = _FailFirst();
    late TestBackend backend;
    backend = await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      overrides: [
        myPhotosProvider.overrideWith(
          (ref) => fail.stream(
            () => backend.photos.watchRecentPhotosForUser('user-1'),
          ),
        ),
      ],
    );
    await pushRouteNoSettle(tester, AppRoutes.memories);
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('memories-error')), findsOneWidget);
    expect(find.text(AlbumStrings.loadError), findsOneWidget);

    await _tapRetry(tester);
    expect(fail.calls, greaterThanOrEqualTo(2));
    expect(find.byKey(const ValueKey('memories-error')), findsNothing);
  });

  testWidgets('expense form: error with retry; unknown expense: not found', (
    tester,
  ) async {
    final fail = _FailFirst();
    late TestBackend backend;
    backend = await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      overrides: [
        expensesProvider.overrideWith(
          (ref, id) => fail.stream(() => backend.expenses.watchExpenses(id)),
        ),
      ],
    );
    await pushRouteNoSettle(tester, AppRoutes.newExpense('event-1'));
    await pumpFrames(tester);
    expect(find.text(EventsStrings.loadError), findsOneWidget);
    expect(find.text(ExpensesStrings.addExpense), findsWidgets);

    await _tapRetry(tester);
    expect(fail.calls, 2);
    expect(find.text(EventsStrings.loadError), findsNothing);
    expect(find.text(ExpensesStrings.payer), findsOneWidget);

    await pushRouteNoSettle(
      tester,
      AppRoutes.editExpense('event-1', 'no-such-expense'),
    );
    await pumpFrames(tester);
    expect(find.text(EventsStrings.notFound), findsOneWidget);
    expect(find.text(EventsStrings.notFoundBody), findsOneWidget);
  });

  testWidgets('photo viewer: dark error with retry and close', (tester) async {
    final fail = _FailFirst();
    late TestBackend backend;
    backend = await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      overrides: [
        eventPhotosProvider.overrideWith(
          (ref, id) => fail.stream(() => backend.photos.watchPhotos(id)),
        ),
      ],
    );
    await pushRouteNoSettle(tester, AppRoutes.eventViewer('event-1'));
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('viewer-error')), findsOneWidget);
    // The slide timer is stopped: the error stays instead of closing.
    await pumpFrames(tester, frames: 70);
    expect(find.byKey(const ValueKey('viewer-error')), findsOneWidget);

    await _tapRetry(tester);
    expect(fail.calls, 2);
    expect(find.byKey(const ValueKey('viewer-error')), findsNothing);
    expect(find.byType(PhotoViewerScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('photo viewer error: the close button leaves', (tester) async {
    await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      overrides: [
        eventPhotosProvider.overrideWith(
          (ref, id) => Stream.error(StateError('offline')),
        ),
      ],
    );
    await pushRouteNoSettle(tester, AppRoutes.eventViewer('event-1'));
    await pumpFrames(tester);
    await tester.tap(find.byTooltip(AlbumStrings.close));
    await pumpFrames(tester);
    expect(find.byType(PhotoViewerScreen), findsNothing);
  });

  testWidgets('memory stories: an error is not endless loading', (
    tester,
  ) async {
    final fail = _FailFirst();
    late TestBackend backend;
    backend = await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      overrides: [
        eventPhotosProvider.overrideWith(
          (ref, id) => fail.stream(() => backend.photos.watchPhotos(id)),
        ),
      ],
    );
    await pushRouteNoSettle(tester, AppRoutes.eventMemoryStories('event-5'));
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('stories-error')), findsOneWidget);
    expect(find.text(MemoryStoriesStrings.loadError), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await _tapRetry(tester);
    expect(fail.calls, 2);
    expect(find.byKey(const ValueKey('stories-error')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
