import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/features/album/domain/photo.dart';
import 'package:etkinlik_organizatoru/features/album/presentation/album_providers.dart';
import 'package:etkinlik_organizatoru/features/album/presentation/album_strings.dart';
import 'package:etkinlik_organizatoru/features/album/presentation/photo_picker.dart';
import 'package:etkinlik_organizatoru/features/album/presentation/photo_viewer_screen.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_strings.dart';
import 'package:etkinlik_organizatoru/features/expenses/presentation/expenses_strings.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_screen.dart';
import 'package:etkinlik_organizatoru/features/summary/presentation/summary_strings.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

class _FakePicker implements PhotoPicker {
  int calls = 0;

  @override
  Future<List<PickedPhoto>> pickFromGallery() async {
    calls++;
    return const [
      PickedPhoto(path: '/fake/a.jpg', width: 1600, height: 1200),
      PickedPhoto(path: '/fake/b.jpg', width: 1200, height: 1600),
    ];
  }

  @override
  Future<List<PickedPhoto>> pickFromCamera() async => const [];
}

// Seeded Belgrad Ormanı Pikniği album, newest first: photo-1-3, 1-2, 1-1
// (Ece, 12/20/30 min ago), 1-6, 1-5, 1-4 (Mert), 1-8, 1-7 (Berk).
const _picnic = 'event-1';

Finder _viewerPhoto(String id) => find.byKey(ValueKey('viewer-$id'));

/// Taps a grid photo and lets the viewer open without settling (its
/// progress animation would run through every photo).
Future<void> _openFromGrid(WidgetTester tester, String photoId) async {
  final finder = find.byKey(ValueKey('grid-$photoId'));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('uploading two picked photos adds them to grid and strip', (
    tester,
  ) async {
    final picker = _FakePicker();
    await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      overrides: [photoPickerProvider.overrideWithValue(picker)],
    );
    await pushRoute(tester, AppRoutes.event(_picnic));
    expect(find.text(AlbumStrings.photoCount(8)), findsOneWidget);

    await tapVisible(tester, find.text(AlbumStrings.album));
    await tapVisible(tester, find.text(AlbumStrings.addPhotos));
    await tapVisible(tester, find.text(AlbumStrings.gallery));

    expect(picker.calls, 1);
    expect(find.text(AlbumStrings.uploaded(2)), findsOneWidget);
    expect(find.byKey(const ValueKey('grid-new-photo-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('grid-new-photo-2')), findsOneWidget);

    // "Benimkiler": Ece's 3 seed photos and the 2 new ones.
    await tapVisible(tester, find.text(AlbumStrings.filterMine));
    expect(find.byKey(const ValueKey('grid-photo-1-6')), findsNothing);
    expect(find.byKey(const ValueKey('grid-new-photo-2')), findsOneWidget);

    await tapVisible(tester, find.byType(BackButton));
    expect(find.text(AlbumStrings.photoCount(10)), findsOneWidget);
    expect(find.byKey(const ValueKey('strip-new-photo-1')), findsOneWidget);
  });

  testWidgets('the uploader sees delete in the viewer', (tester) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await pushRoute(tester, AppRoutes.eventAlbum(_picnic));
    await _openFromGrid(tester, 'photo-1-3');

    expect(_viewerPhoto('photo-1-3'), findsOneWidget);
    expect(find.byTooltip(AlbumStrings.menu), findsOneWidget);

    // Without pumpAndSettle: the viewer keeps animating. The first pump
    // starts the menu/dialog animation, the second finishes it.
    await tester.tap(find.byTooltip(AlbumStrings.menu));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(AlbumStrings.delete));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.widgetWithText(TextButton, AlbumStrings.delete));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(_viewerPhoto('photo-1-3'), findsNothing);
    expect(_viewerPhoto('photo-1-2'), findsOneWidget);
  });

  testWidgets('another member does not see delete', (tester) async {
    await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    await pushRoute(tester, AppRoutes.eventAlbum(_picnic));
    await _openFromGrid(tester, 'photo-1-3');

    expect(_viewerPhoto('photo-1-3'), findsOneWidget);
    expect(find.byTooltip(AlbumStrings.menu), findsNothing);
  });

  testWidgets('viewer advances after 5 seconds and pauses on long-press', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await pushRoute(tester, AppRoutes.eventAlbum(_picnic));
    await _openFromGrid(tester, 'photo-1-3');
    expect(_viewerPhoto('photo-1-3'), findsOneWidget);

    await tester.pump(PhotoViewerScreen.slideDuration);
    await tester.pump();
    expect(_viewerPhoto('photo-1-2'), findsOneWidget);

    final center = tester.getCenter(find.byType(PhotoViewerScreen));
    final gesture = await tester.startGesture(center);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 8));
    expect(_viewerPhoto('photo-1-2'), findsOneWidget);
    await gesture.up();
    await tester.pump(); // the resumed animation starts on this frame

    // A slide completes just after its 5 seconds.
    await tester.pump(
      PhotoViewerScreen.slideDuration + const Duration(milliseconds: 100),
    );
    await tester.pump();
    expect(_viewerPhoto('photo-1-1'), findsOneWidget);

    // Tapping the right side skips ahead.
    await tester.tapAt(Offset(center.dx * 1.8, center.dy));
    await tester.pump();
    expect(_viewerPhoto('photo-1-6'), findsOneWidget);
  });

  testWidgets('home "Anılar" row opens a story; first unseen is marked', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    expect(find.byKey(const Key('home-memories')), findsOneWidget);
    expect(find.text(AlbumStrings.memories), findsOneWidget);
    // Newest pair first: Ece's own picnic photos ("12 dk önce").
    expect(find.text('12 dk önce'), findsOneWidget);

    // The row sits below the memory stories card; bring it above the
    // bottom navigation first.
    await tester.ensureVisible(find.text('12 dk önce'));
    await tester.pump();
    await tester.tap(find.text('12 dk önce'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(_viewerPhoto('photo-1-1'), findsOneWidget);
  });

  testWidgets('Etkinliği Tamamla, then the summary shows the seeds', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await pushRoute(tester, AppRoutes.event(_picnic));
    expect(find.byKey(const Key('event-finished')), findsNothing);

    await tapVisible(tester, find.byTooltip(EventsStrings.menu));
    await tapVisible(tester, find.text(EventsStrings.complete));
    await tapVisible(
      tester,
      find.widgetWithText(TextButton, EventsStrings.complete),
    );
    expect(find.byKey(const Key('event-finished')), findsOneWidget);

    // Reopen is offered for an event the owner marked.
    await tapVisible(tester, find.byTooltip(EventsStrings.menu));
    expect(find.text(EventsStrings.reopen), findsOneWidget);
    expect(find.text(EventsStrings.complete), findsNothing);
    await tester.tapAt(const Offset(10, 400));
    await tester.pumpAndSettle();

    await tapVisible(tester, find.text(EventsStrings.seeSummary));
    expect(
      find.descendant(
        of: find.byKey(const Key('summary-status')),
        matching: find.text(EventsStrings.finished),
      ),
      findsOneWidget,
    );
    // 900 + 240 + 350 + 100 = ₺1.590,00 among 3 "yes" members.
    expect(find.text('₺1.590,00'), findsOneWidget);
    expect(find.text('₺530,00'), findsOneWidget);
    expect(find.text('₺361,66 alacaklısın'), findsOneWidget);
    expect(find.text(ExpensesStrings.tabPayments), findsOneWidget);

    Finder brought(String user, String text) => find.descendant(
      of: find.byKey(ValueKey('brought-$user')),
      matching: find.text(text),
    );
    expect(brought('user-1', 'Piknik örtüsü'), findsOneWidget);
    expect(brought('user-4', 'Ayran ve su'), findsOneWidget);
    expect(brought('user-2', SummaryStrings.broughtNothing), findsOneWidget);
    expect(find.text(AlbumStrings.photoCount(8)), findsOneWidget);

    // Finished events leave "Yaklaşan Etkinlikler".
    await tapVisible(tester, find.byType(BackButton));
    await tapVisible(tester, find.byType(BackButton));
    expect(
      find.descendant(
        of: find.byKey(HomeScreen.upcomingKey),
        matching: find.text('Belgrad Ormanı Pikniği'),
      ),
      findsNothing,
    );
  });
}
