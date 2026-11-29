import 'dart:async';

import 'package:etkinlik_organizatoru/app/router.dart';
import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/core/widgets/gradient_button.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/auth/data/session_store.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/auth_strings.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/login_screen.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/splash_screen.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_wizard.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_wizard_controller.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_screen.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

/// A store whose read waits for [open], like a slow disk at app start.
class _SlowStore extends InMemorySessionStore {
  _SlowStore(super.userId);

  final _gate = Completer<void>();

  void open() => _gate.complete();

  @override
  Future<String?> readUserId() async {
    await _gate.future;
    return super.readUserId();
  }
}

ProviderContainer _container(WidgetTester t) =>
    ProviderScope.containerOf(t.element(find.byType(Navigator).first));

Future<void> _signOut(WidgetTester tester) async {
  await tapVisible(tester, find.byTooltip(HomeStrings.account));
  await tapVisible(tester, find.text(HomeStrings.signOut));
}

void main() {
  testWidgets('splash, not login, while the saved session is unknown', (
    tester,
  ) async {
    final sessions = _SlowStore('user-1');
    await pumpTestApp(
      tester,
      backend: TestBackend(sessions: sessions),
      settle: false,
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    }

    sessions.open();
    await tester.pump();
    // Straight to home: the login screen is never built.
    expect(find.byType(LoginScreen), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('restart: the remembered user opens on home', (tester) async {
    await pumpTestApp(
      tester,
      backend: TestBackend(sessions: InMemorySessionStore('user-1')),
    );
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(richTextContaining('Ece!'), findsOneWidget);
  });

  testWidgets('restart: an unknown remembered user shows login, forgotten', (
    tester,
  ) async {
    final sessions = InMemorySessionStore('new-user-1');
    await pumpTestApp(tester, backend: TestBackend(sessions: sessions));
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text(AuthStrings.sessionExpired), findsNothing);
    expect(sessions.userId, isNull);
  });

  testWidgets('sign-out forgets the session, resets, and has no way back', (
    tester,
  ) async {
    final sessions = InMemorySessionStore('user-1');
    await pumpTestApp(tester, backend: TestBackend(sessions: sessions));
    await pushRoute(tester, AppRoutes.event('event-1'));
    final container = _container(tester);
    // A per-user draft that must not survive the sign-out.
    container
        .read(createWizardProvider.notifier)
        .update((_) => WizardDraft.scratch.copyWith(title: 'Taslak'));
    expect(container.read(createWizardProvider), isNotNull);

    container.read(routerProvider).pop();
    await tester.pumpAndSettle();
    await _signOut(tester);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(sessions.userId, isNull);
    expect(container.read(routerProvider).canPop(), isFalse);
    expect(container.read(createWizardProvider), isNull);
  });

  testWidgets('an expired session: login with the message, once', (
    tester,
  ) async {
    final sessions = InMemorySessionStore('user-1');
    final backend = TestBackend(sessions: sessions);
    await pumpTestApp(tester, backend: backend);
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.runAsync(backend.auth.expireSession);
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text(AuthStrings.sessionExpired), findsOneWidget);
    expect(sessions.userId, isNull);
    expect(_container(tester).read(routerProvider).canPop(), isFalse);

    // Signing in again clears the message; a normal sign-out shows none.
    await tester.enterText(find.byType(TextField).at(0), 'ece@ornek.com');
    await tester.enterText(find.byType(TextField).at(1), fakeSeedPassword);
    await tapVisible(tester, find.byType(GradientButton));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(sessions.userId, 'user-1');
    await _signOut(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text(AuthStrings.sessionExpired), findsNothing);
  });
}
