import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/core/logging/app_logger.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_repository.dart';
import 'package:etkinlik_organizatoru/features/auth/domain/auth_failure.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/auth_strings.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/login_screen.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/sign_up_screen.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/widgets/auth_layout.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/notifications/presentation/notification_strings.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

/// Sign-out fails on the backend, like Supabase offline.
class _OfflineSignOut extends FakeAuthRepository {
  _OfflineSignOut() : super(delay: Duration.zero);

  @override
  Future<void> signOut() async => throw const NetworkFailure();
}

void main() {
  tearDown(AppLogger.clear);

  testWidgets('a failing sign-out still ends on login, logged', (tester) async {
    await pumpTestApp(
      tester,
      backend: TestBackend(auth: _OfflineSignOut()),
      signedInAs: 'ece@ornek.com',
    );
    await tapVisible(tester, find.byTooltip(HomeStrings.account));
    await tapVisible(tester, find.text(HomeStrings.signOut));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(
      AppLogger.recent.where((l) => l.contains('op=auth.signOut')),
      isNotEmpty,
    );
  });

  group('auth links are 48 dp buttons', () {
    void expectButton(WidgetTester tester, String label) {
      final finder = find.widgetWithText(AuthLinkButton, label);
      expect(finder, findsOneWidget, reason: label);
      final size = tester.getSize(finder);
      expect(size.height, greaterThanOrEqualTo(48), reason: label);
      expect(size.width, greaterThanOrEqualTo(48), reason: label);
      final semantics = tester.getSemantics(
        find.descendant(of: finder, matching: find.byType(TextButton)),
      );
      expect(
        semantics.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
        reason: label,
      );
      expect(
        semantics.getSemanticsData().flagsCollection.isButton,
        isTrue,
        reason: label,
      );
    }

    testWidgets('login → "Kayıt Ol" opens sign-up', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpTestApp(tester);
      expectButton(tester, AuthStrings.signUpLink);
      await tapVisible(
        tester,
        find.widgetWithText(AuthLinkButton, AuthStrings.signUpLink),
      );
      expect(find.byType(SignUpScreen), findsOneWidget);
      handle.dispose();
    });

    testWidgets('sign-up: terms, privacy and "Giriş Yap"', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpTestApp(tester);
      await pushRoute(tester, AppRoutes.signUp);
      for (final label in [
        AuthStrings.termsOfUse,
        AuthStrings.privacyPolicy,
        AuthStrings.signInLink,
      ]) {
        await tester.ensureVisible(find.widgetWithText(AuthLinkButton, label));
        await tester.pumpAndSettle();
        expectButton(tester, label);
      }
      await tapVisible(
        tester,
        find.widgetWithText(AuthLinkButton, AuthStrings.termsOfUse),
      );
      // The terms open in a sheet with their title.
      expect(find.text(AuthStrings.termsOfUse), findsWidgets);
      handle.dispose();
    });
  });

  testWidgets('a failed notification delete brings the row back', (
    tester,
  ) async {
    final backend = await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    await tapVisible(tester, find.byTooltip(HomeStrings.notifications));
    const key = ValueKey('notification-notification-8');
    expect(find.byKey(key), findsOneWidget);
    // Gone on the backend without the list hearing of it: the delete fails.
    backend.notificationStore.rows.removeWhere((n) => n.id == 'notification-8');

    await tester.drag(find.byKey(key), const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();

    expect(find.byKey(key), findsOneWidget);
    expect(find.text(NotificationStrings.actionFailed), findsOneWidget);
    expect(find.text(NotificationStrings.deleted), findsNothing);
    expect(
      AppLogger.recent.where((l) => l.contains('op=notifications.delete')),
      isNotEmpty,
    );
  });

  testWidgets('album grid photos and Anılar cards have spoken labels', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    // Home "Anılar": event title, uploader, date.
    expect(
      find.bySemanticsLabel(RegExp(r'^Belgrad Ormanı Pikniği, \w+, \d+ \w+$')),
      findsWidgets,
    );

    await pushRoute(tester, AppRoutes.eventAlbum('event-1'));
    expect(
      find.bySemanticsLabel(RegExp(r'^Fotoğraf 1, \w+ yükledi$')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Fotoğraf 2, \w+ yükledi$')),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('calendar days are 48 dp tall and fill their column', (
    tester,
  ) async {
    await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      size: const Size(320, 568),
    );
    await pushRoute(tester, AppRoutes.calendar);
    final day = find.byKey(const ValueKey('calendar-day-2026-11-24'));
    final next = find.byKey(const ValueKey('calendar-day-2026-11-25'));
    final size = tester.getSize(day);
    expect(size.height, greaterThanOrEqualTo(48));
    // Neighbouring days touch: no dead space between hit areas.
    expect(
      tester.getTopRight(day).dx,
      closeTo(tester.getTopLeft(next).dx, 0.5),
    );
    // A tap near the cell's corner still selects the day.
    await tester.tapAt(tester.getTopLeft(day) + const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(find.text('24 Kasım, Salı'), findsOneWidget);
  });
}
