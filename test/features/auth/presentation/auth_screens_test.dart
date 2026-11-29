import 'dart:async';

import 'package:etkinlik_organizatoru/core/widgets/gradient_button.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_repository.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/auth/domain/app_user.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/auth_strings.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

/// A fake whose sign-in / sign-up never finish until [release] is called.
class _PendingAuthRepository extends FakeAuthRepository {
  _PendingAuthRepository() : super(delay: Duration.zero);

  final _gate = Completer<void>();
  int signInCalls = 0;
  int signUpCalls = 0;

  void release() => _gate.complete();

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    await _gate.future;
    return super.signIn(email: email, password: password);
  }

  @override
  Future<AppUser> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    signUpCalls++;
    await _gate.future;
    return super.signUp(fullName: fullName, email: email, password: password);
  }
}

Future<void> _pumpApp(WidgetTester tester, FakeAuthRepository repo) =>
    pumpTestApp(tester, backend: TestBackend(auth: repo));

Finder _field(String hint) => find.widgetWithText(TextFormField, hint);
Finder _button(String label) => find.widgetWithText(GradientButton, label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  final ece = fakeSeedAccounts.first.user;

  group('Giriş', () {
    testWidgets('signed out start shows the login form', (tester) async {
      await _pumpApp(tester, FakeAuthRepository(delay: Duration.zero));

      expect(_button(AuthStrings.signInButton), findsOneWidget);
      expect(find.text(AuthStrings.forgotPasswordLink), findsOneWidget);
    });

    testWidgets('empty form shows required errors', (tester) async {
      await _pumpApp(tester, FakeAuthRepository(delay: Duration.zero));

      await _tap(tester, _button(AuthStrings.signInButton));

      expect(find.text(AuthStrings.emailRequired), findsOneWidget);
      expect(find.text(AuthStrings.passwordRequired), findsOneWidget);
    });

    testWidgets('invalid e-mail shows a format error', (tester) async {
      await _pumpApp(tester, FakeAuthRepository(delay: Duration.zero));

      await tester.enterText(_field(AuthStrings.email), 'ece@ornek');
      await tester.enterText(_field(AuthStrings.password), 'x');
      await _tap(tester, _button(AuthStrings.signInButton));

      expect(find.text(AuthStrings.emailInvalid), findsOneWidget);
    });

    testWidgets('wrong password shows a Turkish error message', (tester) async {
      await _pumpApp(tester, FakeAuthRepository(delay: Duration.zero));

      await tester.enterText(_field(AuthStrings.email), ece.email);
      await tester.enterText(_field(AuthStrings.password), 'yanlis-sifre');
      await _tap(tester, _button(AuthStrings.signInButton));

      expect(find.text('E-posta veya şifre hatalı.'), findsOneWidget);
      expect(_button(AuthStrings.signInButton), findsOneWidget);
    });

    testWidgets('submit is disabled while loading', (tester) async {
      final repo = _PendingAuthRepository();
      await _pumpApp(tester, repo);

      await tester.enterText(_field(AuthStrings.email), ece.email);
      await tester.enterText(_field(AuthStrings.password), fakeSeedPassword);
      await tester.tap(_button(AuthStrings.signInButton));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(GradientButton));
      await tester.pump();
      expect(repo.signInCalls, 1);

      repo.release();
      await tester.pumpAndSettle();
    });

    testWidgets('successful sign-in reaches the home screen', (tester) async {
      await _pumpApp(tester, FakeAuthRepository(delay: Duration.zero));

      await tester.enterText(_field(AuthStrings.email), ece.email);
      await tester.enterText(_field(AuthStrings.password), fakeSeedPassword);
      await _tap(tester, _button(AuthStrings.signInButton));

      expect(richTextContaining('Ece!'), findsOneWidget);
      expect(find.text(HomeStrings.navHome), findsOneWidget);

      await _tap(tester, find.byTooltip(HomeStrings.account));
      await _tap(tester, find.text(HomeStrings.signOut));
      expect(_button(AuthStrings.signInButton), findsOneWidget);
    });

    testWidgets('forgot password shows a confirmation', (tester) async {
      await _pumpApp(tester, FakeAuthRepository(delay: Duration.zero));

      await _tap(tester, find.text(AuthStrings.forgotPasswordLink));
      await tester.enterText(_field(AuthStrings.email), 'kimse@ornek.com');
      await _tap(tester, _button(AuthStrings.forgotButton));

      expect(find.text(AuthStrings.forgotSentTitle), findsOneWidget);
      expect(find.text(AuthStrings.forgotSentBody), findsOneWidget);
    });
  });

  group('Kayıt', () {
    Future<void> openSignUp(
      WidgetTester tester,
      FakeAuthRepository repo,
    ) async {
      await _pumpApp(tester, repo);
      await _tap(tester, find.text(AuthStrings.signUpLink));
      expect(_button(AuthStrings.signUpButton), findsOneWidget);
    }

    Future<void> fill(
      WidgetTester tester, {
      String name = 'Şule Işık',
      String email = 'sule@ornek.com',
      String password = 'Guclu1234',
      String? repeat,
      bool acceptTerms = true,
    }) async {
      await tester.enterText(_field(AuthStrings.fullName), name);
      await tester.enterText(_field(AuthStrings.email), email);
      await tester.enterText(_field(AuthStrings.password), password);
      await tester.enterText(
        _field(AuthStrings.passwordRepeat),
        repeat ?? password,
      );
      if (acceptTerms) await _tap(tester, find.byType(Checkbox));
    }

    testWidgets('empty form shows every required error', (tester) async {
      await openSignUp(tester, FakeAuthRepository(delay: Duration.zero));

      await _tap(tester, _button(AuthStrings.signUpButton));

      expect(find.text(AuthStrings.fullNameRequired), findsOneWidget);
      expect(find.text(AuthStrings.emailRequired), findsOneWidget);
      expect(find.text(AuthStrings.passwordRequired), findsOneWidget);
      expect(find.text(AuthStrings.passwordRepeatRequired), findsOneWidget);
      expect(find.text(AuthStrings.termsRequired), findsOneWidget);
    });

    testWidgets('invalid input shows format, length and match errors', (
      tester,
    ) async {
      await openSignUp(tester, FakeAuthRepository(delay: Duration.zero));

      await fill(
        tester,
        email: 'sule@',
        password: '1234567',
        repeat: '7654321',
        acceptTerms: false,
      );
      await _tap(tester, _button(AuthStrings.signUpButton));

      expect(find.text(AuthStrings.emailInvalid), findsOneWidget);
      expect(find.text(AuthStrings.passwordTooShort), findsOneWidget);
      expect(find.text(AuthStrings.passwordsDontMatch), findsOneWidget);
      expect(find.text(AuthStrings.termsRequired), findsOneWidget);
    });

    testWidgets('existing e-mail shows a Turkish error message', (
      tester,
    ) async {
      await openSignUp(tester, FakeAuthRepository(delay: Duration.zero));

      await fill(tester, email: ece.email);
      await _tap(tester, _button(AuthStrings.signUpButton));

      expect(
        find.text('Bu e-posta adresiyle zaten bir hesap var.'),
        findsOneWidget,
      );
    });

    testWidgets('submit is disabled while loading', (tester) async {
      final repo = _PendingAuthRepository();
      await openSignUp(tester, repo);

      await fill(tester);
      await tester.tap(_button(AuthStrings.signUpButton));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(GradientButton));
      await tester.pump();
      expect(repo.signUpCalls, 1);

      repo.release();
      await tester.pumpAndSettle();
    });

    testWidgets('successful sign-up reaches the home screen', (tester) async {
      await openSignUp(tester, FakeAuthRepository(delay: Duration.zero));

      await fill(tester);
      await _tap(tester, _button(AuthStrings.signUpButton));

      expect(richTextContaining('Şule!'), findsOneWidget);
    });
  });
}
