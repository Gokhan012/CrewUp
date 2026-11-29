import 'package:etkinlik_organizatoru/app/router.dart';
import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/notifications/domain/app_notification.dart';
import 'package:etkinlik_organizatoru/features/notifications/presentation/notification_strings.dart';
import 'package:etkinlik_organizatoru/features/tasks/presentation/tasks_screen.dart';
import 'package:etkinlik_organizatoru/features/tasks/presentation/tasks_strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

// Seeded unread notifications for Mert: Ece's photos (12 min ago) and
// Selin's rsvp (yesterday).

/// The bell's count badge on the home header.
const _bellBadge = ValueKey('header-badge-${HomeStrings.notifications}');

Finder _badge(String text) =>
    find.descendant(of: find.byKey(_bellBadge), matching: find.text(text));

/// Lets chained async work (fake latency, stream reads) finish; plain
/// pumpAndSettle stops as soon as no frame is scheduled.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}

Future<void> _goHome(WidgetTester tester) async {
  ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
      .read(routerProvider)
      .go(AppRoutes.home);
  await tester.pumpAndSettle();
}

Future<void> _switchTo(WidgetTester tester, String name) async {
  await tapVisible(tester, find.byTooltip(HomeStrings.account));
  await tapVisible(tester, find.text(name));
}

void main() {
  testWidgets('Selin claims a task, Mert sees it, opens it, reads it', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'selin@ornek.com');
    // Abant Kampı (owner Mert): "Kamp ocağı ve tüp" is unassigned.
    await pushRoute(tester, AppRoutes.eventTasks('event-2'));
    await tapVisible(
      tester,
      find.descendant(
        of: find.byKey(const ValueKey('task-2-3')),
        matching: find.text(TasksStrings.claim),
      ),
    );

    await _goHome(tester);
    await _switchTo(tester, 'Mert Kaya');
    expect(_badge('3'), findsOneWidget);

    await tapVisible(tester, find.byTooltip(HomeStrings.notifications));
    final row = richTextContaining('"Kamp ocağı ve tüp" görevini üstlendi.');
    expect(row, findsOneWidget);
    expect(
      find.text(NotificationStrings.day(NotificationDay.today)),
      findsOneWidget,
    );
    expect(
      richTextContaining('Abant Kampı · Selin "Kamp ocağı'),
      findsOneWidget,
    );

    await tapVisible(tester, row);
    await _settle(tester);
    expect(find.byType(TasksScreen), findsOneWidget);

    await _goHome(tester);
    expect(_badge('2'), findsOneWidget);
  });

  testWidgets('"Tümünü okundu say" clears the dot', (tester) async {
    await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    expect(_badge('2'), findsOneWidget);
    await tapVisible(tester, find.byTooltip(HomeStrings.notifications));
    await tapVisible(tester, find.byTooltip(NotificationStrings.markAllRead));
    expect(find.byKey(const ValueKey('unread-notification-7')), findsNothing);
    await tapVisible(tester, find.byType(BackButton));
    expect(find.byKey(_bellBadge), findsNothing);
  });

  testWidgets('filter chips split Etkinlikler and Anılar; swipe deletes', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    await tapVisible(tester, find.byTooltip(HomeStrings.notifications));
    final photos = richTextContaining('Ece 3 fotoğraf ekledi.');
    final rsvp = richTextContaining('Selin katılıyorum dedi.');
    expect(photos, findsOneWidget);
    expect(rsvp, findsOneWidget);

    await tapVisible(tester, find.text(NotificationStrings.memories));
    expect(photos, findsOneWidget);
    expect(rsvp, findsNothing);

    // "Etkinlikler" is also a bottom navigation label now (the screen is
    // inside the shell, as in 05-bildirimler.png): tap the chip.
    await tapVisible(
      tester,
      find.widgetWithText(ChoiceChip, NotificationStrings.events),
    );
    expect(photos, findsNothing);
    expect(rsvp, findsOneWidget);

    await tapVisible(tester, find.text(NotificationStrings.all));
    await tester.drag(
      find.byKey(const ValueKey('notification-notification-8')),
      const Offset(-600, 0),
    );
    await _settle(tester);
    // The delete starts when the dismiss animation ends.
    await _settle(tester);
    expect(rsvp, findsNothing);
    expect(find.text(NotificationStrings.deleted), findsOneWidget);
  });

  testWidgets('a deleted event shows the no-access message', (tester) async {
    final backend = TestBackend();
    // A row whose event no longer exists (as after a delete on the server
    // before the cascade reaches the client).
    backend.notificationStore.rows.add(
      AppNotification(
        id: 'stale',
        recipientId: 'user-3',
        eventId: 'gone',
        type: NotificationType.memberJoined,
        actorId: 'user-1',
        createdAt: TestBackend.now,
      ),
    );
    await pumpTestApp(tester, backend: backend, signedInAs: 'selin@ornek.com');
    await tapVisible(tester, find.byTooltip(HomeStrings.notifications));
    await tapVisible(tester, find.byKey(const ValueKey('notification-stale')));
    await _settle(tester);

    expect(find.text(NotificationStrings.noAccess), findsOneWidget);
    expect(find.byKey(const ValueKey('unread-stale')), findsNothing);
  });
}
