import 'dart:io';

import 'package:etkinlik_organizatoru/app/router.dart';
import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/core/widgets/gradient_button.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/auth/data/supabase_auth_mapping.dart';
import 'package:etkinlik_organizatoru/features/auth/domain/auth_failure.dart';
import 'package:etkinlik_organizatoru/features/auth/domain/password_recovery.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/auth_strings.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/forgot_password_screen.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/login_screen.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/reset_password_screen.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../helpers/test_app.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  const email = 'ece@ornek.com';

  Future<void> openLink(
    WidgetTester tester,
    TestBackend backend, [
    String to = email,
  ]) async {
    backend.auth.openResetLink(to);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester, String password) async {
    await tester.enterText(_key('password-new'), password);
    await tester.enterText(_key('password-repeat'), password);
    await tapVisible(tester, _key('password-save'));
  }

  testWidgets('the link opens the new password screen; saving opens home', (
    tester,
  ) async {
    final backend = await pumpTestApp(tester);
    await openLink(tester, backend);
    expect(find.byType(ResetPasswordScreen), findsOneWidget);

    await save(tester, 'Yeni12345');
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text(AuthStrings.resetDone), findsOneWidget);
    await tester.runAsync(() async {
      await backend.auth.signOut();
      await expectLater(
        backend.auth.signIn(email: email, password: fakeSeedPassword),
        throwsA(isA<InvalidCredentials>()),
      );
      await backend.auth.signIn(email: email, password: 'Yeni12345');
    });
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(ResetPasswordScreen), findsNothing);
  });

  testWidgets('nothing else opens until the password is set', (tester) async {
    final backend = await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    expect(find.byType(HomeScreen), findsOneWidget);
    await openLink(tester, backend);
    expect(find.byType(ResetPasswordScreen), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Navigator).first),
    );
    container.read(routerProvider).go(AppRoutes.events);
    await tester.pumpAndSettle();
    expect(find.byType(ResetPasswordScreen), findsOneWidget);
  });

  testWidgets('a refused password keeps the screen', (tester) async {
    final backend = await pumpTestApp(tester);
    await openLink(tester, backend);
    await save(tester, fakeSeedPassword);
    expect(find.text(AuthStrings.passwordSame), findsOneWidget);
    await save(tester, 'kisa');
    expect(find.text(AuthStrings.passwordTooShort), findsOneWidget);
    expect(find.byType(ResetPasswordScreen), findsOneWidget);
  });

  testWidgets('cancel signs out; the old password still works', (tester) async {
    final backend = await pumpTestApp(tester);
    await openLink(tester, backend);
    await tapVisible(tester, _key('reset-cancel'));
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.runAsync(
      () => backend.auth.signIn(email: email, password: fakeSeedPassword),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('a bad link is explained on login until sign-in', (tester) async {
    final backend = await pumpTestApp(tester);
    await openLink(tester, backend, 'kimse@ornek.com');
    expect(_key('reset-link-failed'), findsOneWidget);
    await tester.runAsync(
      () => backend.auth.signIn(email: email, password: fakeSeedPassword),
    );
    await tester.pumpAndSettle();
    await signOutFromProfile(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(_key('reset-link-failed'), findsNothing);
  });

  testWidgets('a bad link on the "sent" page asks for a new one', (
    tester,
  ) async {
    final backend = await pumpTestApp(tester);
    await tapVisible(tester, find.text(AuthStrings.forgotPasswordLink));
    await tester.enterText(find.byType(TextField), email);
    await tapVisible(tester, find.byType(GradientButton));
    expect(find.text(AuthStrings.forgotSentTitle), findsOneWidget);

    await openLink(tester, backend, 'kimse@ornek.com');
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    expect(_key('reset-link-failed'), findsOneWidget);
    await tapVisible(tester, find.byType(GradientButton));
    expect(find.text(AuthStrings.forgotSentTitle), findsOneWidget);
    expect(_key('reset-link-failed'), findsNothing);
  });

  testWidgets('a bad link does not disturb a signed-in user', (tester) async {
    final backend = await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await openLink(tester, backend, 'kimse@ornek.com');
    expect(find.byType(HomeScreen), findsOneWidget);
    await signOutFromProfile(tester);
    expect(_key('reset-link-failed'), findsNothing);
  });

  testWidgets('the screen cannot be opened without a link', (tester) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Navigator).first),
    );
    container.read(routerProvider).go(AppRoutes.resetPassword);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  test('only our links with a code or an error are accepted', () {
    bool accepts(String url) => PasswordResetLink.accepts(Uri.parse(url));
    expect(accepts('crewup://reset-password?code=x'), isTrue);
    expect(accepts('crewup://reset-password?error=access_denied'), isTrue);
    expect(accepts('crewup://reset-password#error_code=otp_expired'), isTrue);
    expect(accepts('crewup://reset-password'), isFalse);
    expect(accepts('crewup://other?code=x'), isFalse);
    expect(accepts('https://reset-password?code=x'), isFalse);
    expect(accepts('crewup://reset-password#access_token=x'), isFalse);
    expect(accepts('crewup://reset-password?code=x&access_token=y'), isFalse);
    expect(accepts('crewup://reset-password?code=x#access_token=y'), isFalse);
  });

  test('link errors are told apart from other auth errors', () {
    expect(
      isResetLinkError(
        const AuthException(
          'Email link is invalid or has expired',
          statusCode: 'otp_expired',
          code: 'access_denied',
        ),
      ),
      isTrue,
    );
    expect(
      isResetLinkError(
        const AuthApiException(
          'x',
          statusCode: '404',
          code: 'flow_state_not_found',
        ),
      ),
      isTrue,
    );
    expect(
      isResetLinkError(
        const AuthException(
          'Code verifier could not be found in local storage.',
        ),
      ),
      isTrue,
    );
    expect(isResetLinkError(AuthRetryableFetchException()), isFalse);
    expect(
      isResetLinkError(const AuthException('x', code: 'session_not_found')),
      isFalse,
    );
    expect(isResetLinkError(const SocketException('x')), isFalse);
  });

  test('the manifest opens exactly this link', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android:scheme="${PasswordResetLink.scheme}"'));
    expect(manifest, contains('android:host="${PasswordResetLink.host}"'));
    expect(
      manifest,
      matches(RegExp(r'flutter_deeplinking_enabled"\s+android:value="false"')),
    );
  });
}
