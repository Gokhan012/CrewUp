import 'package:etkinlik_organizatoru/app/router.dart';
import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/core/capabilities.dart';
import 'package:etkinlik_organizatoru/core/core_strings.dart';
import 'package:etkinlik_organizatoru/core/logging/debug_log_screen.dart';
import 'package:etkinlik_organizatoru/core/share.dart';
import 'package:etkinlik_organizatoru/core/widgets/app_header.dart';
import 'package:etkinlik_organizatoru/core/widgets/gradient_button.dart';
import 'package:etkinlik_organizatoru/core/widgets/user_avatar.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/auth/domain/auth_failure.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/auth_providers.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/auth_strings.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/login_screen.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_wizard_screen.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/event_detail_screen.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_providers.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_screen.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_strings.dart';
import 'package:etkinlik_organizatoru/features/friends/domain/friend_groups.dart';
import 'package:etkinlik_organizatoru/features/friends/presentation/blocked_screen.dart';
import 'package:etkinlik_organizatoru/features/friends/presentation/friends_screen.dart';
import 'package:etkinlik_organizatoru/features/friends/presentation/friends_strings.dart';
import 'package:etkinlik_organizatoru/features/highlights/presentation/my_tasks_screen.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_screen.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/profile/domain/profile_name.dart';
import 'package:etkinlik_organizatoru/features/profile/domain/profile_stats.dart';
import 'package:etkinlik_organizatoru/features/profile/presentation/about_screen.dart';
import 'package:etkinlik_organizatoru/features/profile/presentation/avatar_picker.dart';
import 'package:etkinlik_organizatoru/features/profile/presentation/change_password_screen.dart';
import 'package:etkinlik_organizatoru/features/profile/presentation/edit_profile_screen.dart';
import 'package:etkinlik_organizatoru/features/profile/presentation/profile_providers.dart';
import 'package:etkinlik_organizatoru/features/profile/presentation/profile_screen.dart';
import 'package:etkinlik_organizatoru/features/profile/presentation/profile_strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

class _FakePicker implements AvatarPicker {
  String? path = 'C:/yok/avatar.jpg';
  Object? error;
  final sources = <AvatarSource>[];

  @override
  Future<String?> pick(AvatarSource source) async {
    sources.add(source);
    if (error case final e?) throw e;
    return path;
  }
}

Finder _key(String key) => find.byKey(ValueKey(key));

ProviderContainer _container(WidgetTester t) =>
    ProviderScope.containerOf(t.element(find.byType(Navigator).first));

Future<void> _back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
}

GradientButton _save(WidgetTester t) =>
    t.widget<GradientButton>(_key('edit-save'));

String? _previewUrl(WidgetTester t) => t
    .widget<UserAvatar>(
      find.descendant(
        of: _key('edit-avatar'),
        matching: find.byType(UserAvatar),
      ),
    )
    .avatarUrl;

final Override _supabase = capabilitiesProvider.overrideWithValue(
  Capabilities.supabase7b,
);

void main() {
  Future<TestBackend> pumpEce(
    WidgetTester t, {
    List<Override> overrides = const [],
    TestBackend? backend,
  }) => pumpTestApp(
    t,
    backend: backend,
    signedInAs: 'ece@ornek.com',
    overrides: overrides,
  );

  group('navigation', () {
    for (final label in [
      HomeStrings.navHome,
      HomeStrings.navEvents,
      HomeStrings.navCreate,
      HomeStrings.navMessages,
      HomeStrings.navFriends,
    ]) {
      testWidgets('the avatar on "$label" opens the profile and back returns', (
        tester,
      ) async {
        await pumpEce(tester);
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        final target = tester.getSize(_key('header-account'));
        expect(target, const Size.square(HeaderAction.target));
        await openProfile(tester);
        expect(find.byType(ProfileScreen), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);

        await _back(tester);
        expect(find.byType(ProfileScreen), findsNothing);
        final shell = _container(tester)
            .read(routerProvider)
            .routerDelegate
            .currentConfiguration
            .uri;
        expect(
          shell.path,
          const {
            HomeStrings.navHome: AppRoutes.home,
            HomeStrings.navEvents: AppRoutes.events,
            HomeStrings.navCreate: AppRoutes.create,
            HomeStrings.navMessages: AppRoutes.messages,
            HomeStrings.navFriends: AppRoutes.friends,
          }[label],
        );
      });
    }

    testWidgets('the tab below keeps its state', (tester) async {
      await pumpEce(tester);
      await tester.tap(find.text(HomeStrings.navEvents));
      await tester.pumpAndSettle();
      final state = tester.state(find.byType(EventsScreen));
      await openProfile(tester);
      await _back(tester);
      expect(tester.state(find.byType(EventsScreen)), same(state));
    });

    testWidgets('"Yakında" tabs have the avatar too', (tester) async {
      await pumpEce(tester, overrides: [_supabase]);
      for (final tab in [HomeStrings.navMessages, HomeStrings.navFriends]) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(find.text(CoreStrings.comingSoon), findsOneWidget);
        await openProfile(tester);
        expect(find.byType(ProfileScreen), findsOneWidget);
        await _back(tester);
      }
    });
  });

  group('profile', () {
    testWidgets('shows me, my stats with labels, and my events', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpEce(tester);
      await openProfile(tester);
      expect(find.text('Ece Yıldız'), findsOneWidget);
      expect(find.text('ece@ornek.com'), findsOneWidget);
      for (final stat in ProfileStat.values) {
        final card = _key('profile-stat-${stat.name}');
        expect(card, findsOneWidget);
        expect(tester.getSize(card).height, greaterThanOrEqualTo(48));
      }
      expect(
        find.bySemanticsLabel(ProfileStrings.statLabel(ProfileStat.events, 5)),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(ProfileStrings.statLabel(ProfileStat.friends, 2)),
        findsOneWidget,
      );
      await tapVisible(tester, _key('profile-event-event-1'));
      expect(find.byType(EventDetailScreen), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('event stats open the events tab with their filter', (
      tester,
    ) async {
      await pumpEce(tester);
      ChoiceChip chip(String label) =>
          tester.widget(find.widgetWithText(ChoiceChip, label));

      await openProfile(tester);
      await tapVisible(tester, _key('profile-stat-owned'));
      expect(find.byType(EventsScreen), findsOneWidget);
      expect(find.byType(ProfileScreen), findsNothing);
      expect(chip(EventsStrings.filterOwned).selected, isTrue);

      await openProfile(tester);
      await tapVisible(tester, _key('profile-stat-events'));
      expect(chip(EventsStrings.filterAll).selected, isTrue);
    });

    testWidgets('the task stat opens Görevlerim; back returns', (tester) async {
      await pumpEce(tester);
      await openProfile(tester);
      await tapVisible(tester, _key('profile-stat-doneTasks'));
      expect(find.byType(MyTasksScreen), findsOneWidget);
      await _back(tester);
      expect(find.byType(ProfileScreen), findsOneWidget);
    });

    testWidgets('the friends stat opens the friends tab', (tester) async {
      await pumpEce(tester);
      await openProfile(tester);
      await tapVisible(tester, _key('profile-stat-friends'));
      expect(find.byType(FriendsScreen), findsOneWidget);
      expect(find.byType(ProfileScreen), findsNothing);
    });

    testWidgets('"Tümünü gör" opens the events tab', (tester) async {
      await pumpEce(tester);
      await openProfile(tester);
      await tapVisible(tester, find.text(ProfileStrings.seeAll));
      expect(find.byType(EventsScreen), findsOneWidget);
    });

    testWidgets('no events: "Etkinlik planla" opens the wizard', (
      tester,
    ) async {
      await pumpEce(
        tester,
        overrides: [
          myEventsProvider.overrideWith((ref) => Stream.value(const [])),
        ],
      );
      await openProfile(tester);
      await tapVisible(tester, _key('profile-plan-event'));
      expect(find.byType(CreateWizardScreen), findsOneWidget);
    });

    testWidgets('a failed load shows "Tekrar dene", which recovers', (
      tester,
    ) async {
      var fail = true;
      final backend = TestBackend();
      await pumpEce(
        tester,
        backend: backend,
        overrides: [
          myEventsProvider.overrideWith(
            (ref) => fail
                ? Stream.error(Exception('x'))
                : backend.events.watchMyEvents('user-1'),
          ),
        ],
      );
      await openProfile(tester);
      expect(find.text(ProfileStrings.loadError), findsOneWidget);
      final retry = find.text(CoreStrings.retry).first;
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      fail = false;
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(_key('profile-stat-events'), findsOneWidget);
    });

    testWidgets('friend code: copy and share', (tester) async {
      final shared = <String>[];
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await pumpEce(
        tester,
        overrides: [
          textSharerProvider.overrideWithValue((t) async => shared.add(t)),
        ],
      );
      await openProfile(tester);
      final code = FriendCode.forUser('user-1');
      expect(find.text(FriendCode.display(code)), findsOneWidget);
      await tapVisible(tester, find.byTooltip(FriendsStrings.copyCode));
      expect(copied, code);
      await tapVisible(tester, find.byTooltip(FriendsStrings.shareCode));
      expect(shared, [FriendsStrings.shareCodeText(code)]);

      await tapVisible(tester, _key('profile-tile-code'));
      expect(_key('my-friend-code'), findsOneWidget);
    });

    testWidgets('tiles: blocked, about with licenses, debug log', (
      tester,
    ) async {
      await pumpEce(tester);
      await openProfile(tester);
      await tapVisible(tester, _key('profile-tile-blocked'));
      expect(find.byType(BlockedScreen), findsOneWidget);
      await _back(tester);

      await tapVisible(tester, _key('profile-tile-animations'));
      expect(find.text(ProfileStrings.animationsBody), findsOneWidget);
      await _back(tester);

      await tapVisible(tester, _key('profile-tile-about'));
      expect(find.byType(AboutScreen), findsOneWidget);
      expect(
        find.text(ProfileStrings.version(CoreStrings.appVersion)),
        findsOneWidget,
      );
      await tapVisible(tester, find.text(AuthStrings.privacyPolicy));
      expect(find.byType(BottomSheet), findsOneWidget);
      await _back(tester);
      await tapVisible(tester, _key('about-licenses'));
      expect(find.byType(LicensePage), findsOneWidget);
      await _back(tester);
      await _back(tester);
      expect(find.byType(ProfileScreen), findsOneWidget);

      await tapVisible(tester, _key('profile-tile-log'));
      expect(find.byType(DebugLogScreen), findsOneWidget);
    });

    testWidgets('Supabase flags: no friends parts, three stats', (
      tester,
    ) async {
      await pumpEce(tester, overrides: [_supabase]);
      await openProfile(tester);
      for (final key in [
        'profile-friend-code',
        'profile-stat-friends',
        'profile-tile-blocked',
        'profile-tile-code',
      ]) {
        expect(_key(key), findsNothing, reason: key);
      }
      expect(_key('profile-stat-doneTasks'), findsOneWidget);
      expect(_key('profile-tile-password'), findsOneWidget);
    });

    testWidgets('sign out: asks, then login with no way back', (tester) async {
      await pumpEce(tester);
      await openProfile(tester);
      await tapVisible(tester, _key('profile-sign-out'));
      await tapVisible(tester, find.text(ProfileStrings.cancel));
      expect(find.byType(ProfileScreen), findsOneWidget);

      final container = _container(tester);
      await _back(tester);
      await signOutFromProfile(tester);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(ProfileScreen), findsNothing);
      expect(container.read(routerProvider).canPop(), isFalse);
      expect(container.read(currentUserProvider), isNull);
    });

    testWidgets('the user switcher works after a password change', (
      tester,
    ) async {
      final backend = await pumpEce(tester);
      await tester.runAsync(() => backend.auth.changePassword('Yeni12345'));
      await switchUser(tester, 'user-2');
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(richTextContaining('Mert!'), findsOneWidget);
      await switchUser(tester, 'user-1');
      expect(richTextContaining('Ece!'), findsOneWidget);
    });
  });

  group('edit', () {
    Future<void> openEdit(WidgetTester t) async {
      await openProfile(t);
      await tapVisible(t, _key('profile-edit'));
      expect(find.byType(EditProfileScreen), findsOneWidget);
    }

    testWidgets('a new name shows at once everywhere', (tester) async {
      final backend = await pumpEce(tester);
      await openEdit(tester);
      expect(find.text('10/100'), findsOneWidget);
      expect(_save(tester).onPressed, isNull);

      await tester.enterText(_key('edit-name'), '  Defne Işık ');
      await tester.pump();
      expect(find.text('10/100'), findsOneWidget);
      expect(_save(tester).onPressed, isNotNull);
      await tapVisible(tester, _key('edit-save'));

      expect(find.byType(EditProfileScreen), findsNothing);
      expect(find.text(ProfileStrings.saved), findsOneWidget);
      expect(find.text('Defne Işık'), findsOneWidget);
      expect(find.text('DI'), findsOneWidget);
      expect(backend.store.byId('user-1')!.fullName, 'Defne Işık');

      await _back(tester);
      expect(richTextContaining('Defne!'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(HomeScreen.avatarKey),
          matching: find.text('DI'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('validation under the field', (tester) async {
      await pumpEce(tester);
      await openEdit(tester);
      for (final (text, error) in [
        ('   ', ProfileNameError.required),
        ('a' * 101, ProfileNameError.tooLong),
      ]) {
        await tester.enterText(_key('edit-name'), text);
        await tester.pump();
        expect(find.text(ProfileStrings.nameError(error)), findsOneWidget);
        expect(_save(tester).onPressed, isNull);
      }
      await tester.enterText(_key('edit-name'), 'Ece Yıldız ');
      await tester.pump();
      expect(_save(tester).onPressed, isNull);
    });

    testWidgets('unsaved changes ask before leaving', (tester) async {
      await pumpEce(tester);
      await openEdit(tester);
      await tester.enterText(_key('edit-name'), 'Defne');
      await tester.pumpAndSettle();
      await _back(tester);
      expect(find.text(ProfileStrings.discardTitle), findsOneWidget);
      await tapVisible(tester, find.text(ProfileStrings.keepEditing));
      expect(find.byType(EditProfileScreen), findsOneWidget);

      await tapVisible(tester, find.byType(BackButton));
      await tapVisible(tester, find.text(ProfileStrings.discard));
      expect(find.byType(EditProfileScreen), findsNothing);
      expect(find.text('Ece Yıldız'), findsOneWidget);
    });

    testWidgets('without changes it just leaves', (tester) async {
      await pumpEce(tester);
      await openEdit(tester);
      await _back(tester);
      expect(find.text(ProfileStrings.discardTitle), findsNothing);
      expect(find.byType(EditProfileScreen), findsNothing);
    });

    testWidgets('photo: pick, save, show, remove', (tester) async {
      final semantics = tester.ensureSemantics();
      final picker = _FakePicker();
      final backend = await pumpEce(
        tester,
        overrides: [avatarPickerProvider.overrideWithValue(picker)],
      );
      await openEdit(tester);
      await tapVisible(tester, find.text(ProfileStrings.addPhoto));
      expect(find.text(ProfileStrings.removePhoto), findsNothing);
      await tapVisible(tester, find.text(ProfileStrings.fromGallery));
      expect(picker.sources, [AvatarSource.gallery]);
      expect(_previewUrl(tester), picker.path);
      expect(backend.store.byId('user-1')!.avatarUrl, isNull);
      await tapVisible(tester, _key('edit-save'));
      expect(backend.store.byId('user-1')!.avatarUrl, picker.path);
      expect(find.bySemanticsLabel(ProfileStrings.photoLabel), findsOneWidget);

      await tapVisible(tester, _key('profile-edit'));
      await tapVisible(tester, find.text(ProfileStrings.changePhoto));
      await tapVisible(tester, find.text(ProfileStrings.removePhoto));
      expect(_previewUrl(tester), isNull);
      await tapVisible(tester, _key('edit-save'));
      expect(backend.store.byId('user-1')!.avatarUrl, isNull);
      semantics.dispose();
    });

    testWidgets('a cancelled or failing picker changes nothing', (
      tester,
    ) async {
      final picker = _FakePicker()..path = null;
      await pumpEce(
        tester,
        overrides: [avatarPickerProvider.overrideWithValue(picker)],
      );
      await openEdit(tester);
      await tapVisible(tester, find.text(ProfileStrings.addPhoto));
      await tapVisible(tester, find.text(ProfileStrings.fromCamera));
      expect(picker.sources, [AvatarSource.camera]);
      expect(_save(tester).onPressed, isNull);

      picker.error = PlatformException(code: 'camera_access_denied');
      await tapVisible(tester, find.text(ProfileStrings.addPhoto));
      await tapVisible(tester, find.text(ProfileStrings.fromCamera));
      expect(find.text(ProfileStrings.pickFailed), findsOneWidget);
      expect(_previewUrl(tester), isNull);
    });

    testWidgets('Supabase flags: no photo option', (tester) async {
      await pumpEce(tester, overrides: [_supabase]);
      await openEdit(tester);
      expect(_key('edit-photo'), findsNothing);
      expect(_key('edit-name'), findsOneWidget);
    });
  });

  group('password', () {
    Future<void> openPassword(WidgetTester t) async {
      await openProfile(t);
      await tapVisible(t, _key('profile-tile-password'));
      expect(find.byType(ChangePasswordScreen), findsOneWidget);
    }

    Future<void> fill(WidgetTester t, String password, [String? repeat]) async {
      await t.enterText(_key('password-new'), password);
      await t.enterText(_key('password-repeat'), repeat ?? password);
      await tapVisible(t, _key('password-save'));
    }

    testWidgets('changes it: the new one signs in, the old one fails', (
      tester,
    ) async {
      await pumpEce(tester);
      await openPassword(tester);
      await fill(tester, 'Yeni12345');
      expect(find.text(ProfileStrings.passwordSaved), findsOneWidget);
      expect(find.byType(ProfileScreen), findsOneWidget);
      await _back(tester);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await signOutFromProfile(tester);

      Future<void> signIn(String password) async {
        await tester.enterText(find.byType(TextField).at(0), 'ece@ornek.com');
        await tester.enterText(find.byType(TextField).at(1), password);
        await tapVisible(tester, find.byType(GradientButton));
      }

      await signIn(fakeSeedPassword);
      expect(find.byType(LoginScreen), findsOneWidget);
      await signIn('Yeni12345');
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('errors in Turkish under the fields', (tester) async {
      await pumpEce(tester);
      await openPassword(tester);
      await fill(tester, 'kisa');
      expect(find.text(AuthStrings.passwordTooShort), findsOneWidget);
      await fill(tester, 'Yeni12345', 'baska');
      expect(find.text(AuthStrings.passwordsDontMatch), findsOneWidget);
      await fill(tester, fakeSeedPassword);
      expect(
        find.text(AuthStrings.failure(const SamePassword())),
        findsOneWidget,
      );
      await fill(tester, 'Yeni12345');
      expect(find.byType(ChangePasswordScreen), findsNothing);
    });

    testWidgets('show and hide', (tester) async {
      await pumpEce(tester);
      await openPassword(tester);
      bool hidden() => tester
          .widget<TextField>(
            find.descendant(
              of: _key('password-new'),
              matching: find.byType(TextField),
            ),
          )
          .obscureText;
      expect(hidden(), isTrue);
      await tapVisible(tester, find.byTooltip(AuthStrings.showPassword).first);
      expect(hidden(), isFalse);
    });
  });
}
