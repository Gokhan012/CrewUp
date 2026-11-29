import 'dart:async';
import 'dart:ui' as ui;

import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/features/memory_stories/presentation/memory_stories_export.dart';
import 'package:etkinlik_organizatoru/features/memory_stories/presentation/memory_stories_providers.dart';
import 'package:etkinlik_organizatoru/features/memory_stories/presentation/memory_stories_screen.dart';
import 'package:etkinlik_organizatoru/features/memory_stories/presentation/memory_stories_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

Finder _card(int i) => find.byKey(ValueKey('story-card-$i'));

/// Opens the memory stories from the event detail without settling (the progress
/// animation keeps running).
Future<void> _openMemoryStories(WidgetTester tester) async {
  final button = find.text(MemoryStoriesStrings.watch);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('button hidden on a planned event, shown on a finished one', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await pushRoute(tester, AppRoutes.event('event-1'));
    expect(find.text(MemoryStoriesStrings.watch), findsNothing);

    await tapVisible(tester, find.byType(BackButton));
    await pushRoute(tester, AppRoutes.event('event-5'));
    expect(find.text(MemoryStoriesStrings.watch), findsOneWidget);
  });

  testWidgets('Ev Partisi: 7 cards, next card after the slide duration', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await pushRoute(tester, AppRoutes.event('event-5'));
    await _openMemoryStories(tester);

    expect(find.byType(MemoryStoriesScreen), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(7));
    expect(_card(0), findsOneWidget);
    expect(find.text('Ev Partisi'), findsWidgets);

    await tester.pump(
      MemoryStoriesScreen.slideDuration + const Duration(milliseconds: 100),
    );
    await tester.pump();
    expect(_card(1), findsOneWidget);
    expect(find.text(MemoryStoriesStrings.timeHeadline), findsOneWidget);

    // Tap right skips to the money card.
    final center = tester.getCenter(_card(1));
    await tester.tapAt(Offset(center.dx * 1.6, center.dy));
    await tester.pump();
    expect(_card(2), findsOneWidget);
    expect(find.text('₺1.200,00'), findsOneWidget);
  });

  testWidgets('sharing one card exports a 1080×1920 PNG', (tester) async {
    final shared = Completer<List<MemoryStoryImage>>();
    await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      overrides: [
        memoryStorySharerProvider.overrideWithValue((files) async {
          shared.complete(files);
        }),
      ],
    );
    await pushRoute(tester, AppRoutes.event('event-5'));
    await _openMemoryStories(tester);

    await tester.tap(find.text(MemoryStoriesStrings.share));
    // Rendering and PNG encoding run in the engine: let real time pass.
    for (var i = 0; i < 50 && !shared.isCompleted; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(shared.isCompleted, isTrue);

    final files = await shared.future;
    expect(files, hasLength(1));
    expect(files.single.name, 'ev-partisi-ani-hikayesi-1.png');
    expect(files.single.file.mimeType, 'image/png');

    final size = await tester.runAsync(() async {
      final bytes = await files.single.file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final result = (frame.image.width, frame.image.height);
      frame.image.dispose();
      return result;
    });
    expect(size, (memoryStoryExportWidth, memoryStoryExportHeight));
    expect(size, (1080, 1920));
    expect(find.text(MemoryStoriesStrings.shareFailed), findsNothing);
  });

  testWidgets('home card for a recently finished event', (tester) async {
    // Ev Partisi was marked finished 2 days ago.
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    expect(find.byKey(const ValueKey('stories-ready-event-5')), findsOneWidget);
    expect(
      find.text(MemoryStoriesStrings.readyBody('Ev Partisi')),
      findsOneWidget,
    );

    await tester.tap(find.text(MemoryStoriesStrings.readyHeadline));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(MemoryStoriesScreen), findsOneWidget);
  });

  testWidgets('no home card 14 days after finishing', (tester) async {
    // 13 days later Ev Partisi finished 15 days ago; Belgrad Ormanı
    // Pikniği (chosen time + 1 day passed) is the new one.
    await pumpTestApp(
      tester,
      backend: TestBackend(uiClockOffset: const Duration(days: 13)),
      signedInAs: 'ece@ornek.com',
    );
    expect(find.byKey(const ValueKey('stories-ready-event-5')), findsNothing);
    expect(find.byKey(const ValueKey('stories-ready-event-1')), findsOneWidget);
  });
}
