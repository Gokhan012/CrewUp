import 'dart:async';

import 'package:etkinlik_organizatoru/app/router.dart';
import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/core/capabilities.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_wizard.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_strings.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_providers.dart';
import 'package:etkinlik_organizatoru/features/friends/presentation/friends_strings.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/messages/domain/message.dart';
import 'package:etkinlik_organizatoru/features/messages/presentation/messages_providers.dart';
import 'package:etkinlik_organizatoru/features/messages/presentation/messages_strings.dart';
import 'package:etkinlik_organizatoru/features/notifications/presentation/notification_strings.dart';
import 'package:etkinlik_organizatoru/features/profile/presentation/profile_strings.dart';
import 'package:etkinlik_organizatoru/features/search/presentation/search_strings.dart';
import 'package:etkinlik_organizatoru/features/memory_stories/presentation/memory_stories_screen.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_repository.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/auth/data/session_store.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/auth_strings.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/splash_screen.dart';
import 'package:etkinlik_organizatoru/features/auth/domain/app_user.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/auth_providers.dart';
import 'package:etkinlik_organizatoru/features/friends/presentation/friends_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

class _NeverReadStore extends InMemorySessionStore {
  @override
  Future<String?> readUserId() => Completer<String?>().future;
}

Future<void> _open(WidgetTester tester, String location) async {
  ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
      .read(routerProvider)
      .push(location);
  await pumpFrames(tester);
}

Future<void> _tapInFriends(WidgetTester t, Finder finder) async {
  await t.scrollUntilVisible(
    finder,
    200,
    scrollable: find
        .descendant(
          of: find.byKey(const PageStorageKey('friends-mine')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await pumpFrames(t, frames: 3);
  await t.tap(finder);
}

Future<void> _tapShown(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await pumpFrames(t, frames: 3);
  await t.tap(finder);
}

void _addLongNamedFriends(WidgetTester t, int n) {
  final container = ProviderScope.containerOf(
    t.element(find.byType(Navigator).first),
  );
  final users = container.read(fakeUserStoreProvider);
  final social = container.read(fakeSocialStoreProvider);
  for (var i = 0; i < n; i++) {
    users.add(
      FakeAccount(
        AppUser(
          id: 'long-$i',
          fullName: 'Muhammed Mustafa Abdurrahmanoğulları $i',
          email: 'long$i@ornek.com',
        ),
        'gizli-sifre-123',
      ),
    );
    social.update(
      (g) => g
          .sendRequest('user-1', 'long-$i', TestBackend.now)
          .accept('long-$i', 'user-1', TestBackend.now),
    );
  }
}

void main() {
  final screens = <(String, Future<void> Function(WidgetTester))>[
    ('home', (t) async => pumpFrames(t)),
    ('notifications', (t) => _open(t, AppRoutes.notifications)),
    (
      'notifications, Anılar chip',
      (t) async {
        await _open(t, AppRoutes.notifications);
        final chip = find.widgetWithText(
          ChoiceChip,
          NotificationStrings.memories,
        );
        await t.ensureVisible(chip);
        await pumpFrames(t, frames: 3);
        await t.tap(chip);
        await pumpFrames(t);
      },
    ),
    ('search', (t) => _open(t, AppRoutes.search)),
    (
      'search results',
      (t) async {
        await _open(t, AppRoutes.search);
        await t.enterText(find.byType(TextField), 'a');
        await pumpFrames(t);
      },
    ),
    (
      'search filters sheet',
      (t) async {
        await _open(t, AppRoutes.search);
        await t.tap(find.byTooltip(SearchStrings.filters));
        await pumpFrames(t);
      },
    ),
    ('friends', (t) => _open(t, AppRoutes.friends)),
    (
      'friends, no match',
      (t) async {
        await _open(t, AppRoutes.friends);
        await t.enterText(find.byType(TextField), 'zzz');
        await pumpFrames(t);
        expect(find.text(FriendsStrings.noMatch), findsOneWidget);
      },
    ),
    ('friend detail', (t) => _open(t, AppRoutes.friend('user-2'))),
    (
      'friends, user search',
      (t) async {
        await _open(t, AppRoutes.friends);
        await t.enterText(find.byKey(const ValueKey('friends-search')), 'zey');
        await pumpFrames(t, frames: 3);
        await _tapShown(t, find.byKey(const ValueKey('search-users')));
        await pumpFrames(t);
        expect(find.text(FriendsStrings.users), findsOneWidget);
      },
    ),
    for (final (section, name) in const [(1, 'requests'), (2, 'discover')])
      (
        'friends, $name',
        (t) async {
          await _open(t, AppRoutes.friends);
          await _tapShown(t, find.byKey(ValueKey('friends-section-$section')));
          await pumpFrames(t);
        },
      ),
    (
      'friends, groups',
      (t) async {
        await _open(t, AppRoutes.friends);
        await _tapShown(t, find.byKey(const ValueKey('friends-filter-groups')));
        await pumpFrames(t);
        expect(find.byKey(const ValueKey('group-group-1')), findsOne);
      },
    ),
    (
      'friends, many with long names',
      (t) async {
        _addLongNamedFriends(t, 12);
        await _open(t, AppRoutes.friends);
        await _tapInFriends(t, find.byKey(const ValueKey('favorite-long-0')));
        await pumpFrames(t);
      },
    ),
    (
      'add friend sheet',
      (t) async {
        await _open(t, AppRoutes.friends);
        await _tapShown(t, find.byKey(const ValueKey('friends-add')));
        await pumpFrames(t);
        await t.enterText(
          find.byKey(const ValueKey('friend-code-input')),
          'ABC',
        );
        await _tapShown(t, find.byKey(const ValueKey('friend-code-send')));
        await pumpFrames(t);
      },
    ),
    (
      'group editor sheet',
      (t) async {
        await _open(t, AppRoutes.friends);
        await _tapShown(t, find.byKey(const ValueKey('friends-filter-groups')));
        await pumpFrames(t, frames: 3);
        await _tapShown(t, find.byKey(const ValueKey('group-group-1')));
        await pumpFrames(t);
        expect(find.byKey(const ValueKey('group-name')), findsOne);
      },
    ),
    (
      'invite to event sheet',
      (t) async {
        await _open(t, AppRoutes.friends);
        await _tapInFriends(t, find.byKey(const ValueKey('invite-user-3')));
        await pumpFrames(t);
      },
    ),
    ('blocked, empty', (t) => _open(t, AppRoutes.blockedUsers)),
    (
      'blocked, with people',
      (t) async {
        final social = ProviderScope.containerOf(
          t.element(find.byType(Navigator).first),
        ).read(fakeSocialStoreProvider);
        for (final id in ['user-2', 'user-9', 'user-10']) {
          social.update((g) => g.block('user-1', id, TestBackend.now));
        }
        await _open(t, AppRoutes.blockedUsers);
      },
    ),
    (
      'messages, unread filter',
      (t) async {
        await _open(t, AppRoutes.messages);
        await _tapShown(t, find.byKey(const ValueKey('conversations-unread')));
        await pumpFrames(t);
      },
    ),
    (
      'friends, Berk (no requests)',
      (t) async {
        await _open(t, AppRoutes.friends);
      },
    ),
    ('messages', (t) => _open(t, AppRoutes.messages)),
    (
      'chat, long word and "Görüldü"',
      (t) async {
        final container = ProviderScope.containerOf(
          t.element(find.byType(Navigator).first),
        );
        final repo = container.read(messageRepositoryProvider);
        final id = Conversation.idFor('user-1', 'user-2');
        await t.runAsync(() async {
          await repo.send(id, 'a' * 300, userId: 'user-1');
          await repo.send(id, 'Pikniğe geliyor musun?', userId: 'user-1');
          await repo.markRead(id, userId: 'user-2');
        });
        await _open(t, AppRoutes.chat(id));
        expect(find.text(MessagesStrings.seen), findsOne);
      },
    ),
    ('messages, Mert', (t) => _open(t, AppRoutes.messages)),
    (
      'chat',
      (t) async {
        await _open(t, AppRoutes.chat(Conversation.idFor('user-1', 'user-2')));
        await t.enterText(find.byKey(const ValueKey('chat-input')), 'a' * 950);
        await pumpFrames(t, frames: 3);
        expect(find.text('950/1000'), findsOneWidget);
      },
    ),
    (
      'new message sheet',
      (t) async {
        await _open(t, AppRoutes.messages);
        await t.tap(find.byTooltip(MessagesStrings.newMessage));
        await pumpFrames(t);
      },
    ),
    ('create hub', (t) => _open(t, AppRoutes.create)),
    (
      'create hub, past events and tips',
      (t) async {
        await _open(t, AppRoutes.create);
        await t.ensureVisible(find.byKey(const ValueKey('tips')));
        await pumpFrames(t, frames: 3);
      },
    ),
    (
      'friend picker sheet',
      (t) async {
        await _open(t, AppRoutes.create);
        final card = find.byKey(const ValueKey('create-friends'));
        await t.ensureVisible(card);
        await pumpFrames(t, frames: 3);
        await t.tap(card);
        await pumpFrames(t);
        expect(find.text(CreateStrings.pickFriends), findsOneWidget);
      },
    ),
    for (final step in WizardStep.values)
      (
        'wizard ${step.name}',
        (t) async {
          await openWizardAt(
            t,
            step,
            title: 'Karadeniz Yaylalarında Uzun Bir Doğa Yürüyüşü Haftası',
          );
          expect(find.byKey(ValueKey('wizard-step-${step.name}')), findsOne);
        },
      ),
    (
      'wizard, errors shown',
      (t) async {
        await openWizardAt(t, WizardStep.details, title: '');
        await t.tap(find.byKey(const ValueKey('wizard-next')));
        await pumpFrames(t, frames: 3);
        expect(
          find.text(CreateStrings.issue(WizardIssue.titleRequired)),
          findsOne,
        );
      },
    ),
    (
      'wizard, task sheet',
      (t) async {
        await openWizardAt(t, WizardStep.tasks);
        final add = find.byKey(const ValueKey('wizard-add-task'));
        await t.ensureVisible(add);
        await pumpFrames(t, frames: 3);
        await t.tap(add);
        await pumpFrames(t);
        expect(find.byKey(const ValueKey('wizard-task-title')), findsOne);
      },
    ),
    (
      'wizard, close dialog',
      (t) async {
        await openWizardAt(t, WizardStep.time);
        await t.tap(find.byKey(const ValueKey('wizard-close')));
        await pumpFrames(t, frames: 3);
        expect(find.text(CreateStrings.closeTitle), findsOne);
      },
    ),
    (
      'create hub with a draft',
      (t) async {
        await openWizardAt(t, WizardStep.time);
        ProviderScope.containerOf(t.element(find.byType(Navigator).first))
            .read(routerProvider)
            .pop();
        await pumpFrames(t);
        await _open(t, AppRoutes.create);
        expect(find.byKey(const ValueKey('create-draft')), findsOne);
      },
    ),
    ('event detail', (t) => _open(t, AppRoutes.event('event-1'))),
    ('poll', (t) => _open(t, AppRoutes.eventPoll('event-1'))),
    ('tasks', (t) => _open(t, AppRoutes.eventTasks('event-1'))),
    (
      'memory stories',
      (t) async {
        await _open(t, AppRoutes.eventMemoryStories('event-5'));
        expect(find.byType(MemoryStoriesScreen), findsOneWidget);
      },
    ),
    ('login', (t) async => pumpFrames(t)),
    ('sign up', (t) => _open(t, AppRoutes.signUp)),
    (
      'events tab',
      (t) async {
        await t.tap(find.text(HomeStrings.navEvents));
        await pumpFrames(t);
      },
    ),
    ('home, loading', (t) async => pumpFrames(t)),
    (
      'expenses, payments',
      (t) => _open(t, AppRoutes.eventExpenses('event-1', tab: 2)),
    ),
    (
      'memory stories, not ready',
      (t) => _open(t, AppRoutes.eventMemoryStories('event-1')),
    ),
    ('profile', (t) => _open(t, AppRoutes.profile)),
    (
      'profile, scrolled to the end',
      (t) async {
        await _open(t, AppRoutes.profile);
        await t.ensureVisible(find.byKey(const ValueKey('profile-sign-out')));
        await pumpFrames(t, frames: 3);
      },
    ),
    ('profile, long name', (t) => _open(t, AppRoutes.profile)),
    ('profile, loading', (t) => _open(t, AppRoutes.profile)),
    ('profile, failed', (t) => _open(t, AppRoutes.profile)),
    ('profile, no events', (t) => _open(t, AppRoutes.profile)),
    ('profile, Supabase flags', (t) => _open(t, AppRoutes.profile)),
    (
      'profile, sign-out dialog',
      (t) async {
        await _open(t, AppRoutes.profile);
        await _tapShown(t, find.byKey(const ValueKey('profile-sign-out')));
        await pumpFrames(t);
        expect(find.text(ProfileStrings.signOutTitle), findsOne);
      },
    ),
    (
      'profile, user switcher',
      (t) async {
        await _open(t, AppRoutes.profile);
        await _tapShown(t, find.byKey(const ValueKey('profile-tile-switch')));
        await pumpFrames(t);
        expect(find.byKey(const ValueKey('switch-user-2')), findsOne);
      },
    ),
    (
      'profile, friend code sheet',
      (t) async {
        await _open(t, AppRoutes.profile);
        await _tapShown(t, find.byKey(const ValueKey('profile-tile-code')));
        await pumpFrames(t);
        expect(find.byKey(const ValueKey('my-friend-code')), findsOne);
      },
    ),
    ('profile tasks', (t) => _open(t, AppRoutes.profileTasks)),
    ('profile blocked', (t) => _open(t, AppRoutes.profileBlocked)),
    ('edit profile', (t) => _open(t, AppRoutes.editProfile)),
    (
      'edit profile, too long',
      (t) async {
        await _open(t, AppRoutes.editProfile);
        await t.enterText(find.byKey(const ValueKey('edit-name')), 'a' * 130);
        await pumpFrames(t, frames: 3);
        expect(find.text('130/100'), findsOne);
      },
    ),
    (
      'edit profile, discard dialog',
      (t) async {
        await _open(t, AppRoutes.editProfile);
        await t.enterText(find.byKey(const ValueKey('edit-name')), 'Ece');
        await pumpFrames(t, frames: 3);
        await t.binding.handlePopRoute();
        await pumpFrames(t);
        expect(find.text(ProfileStrings.discardTitle), findsOne);
      },
    ),
    (
      'edit profile, photo sheet',
      (t) async {
        await _open(t, AppRoutes.editProfile);
        await _tapShown(t, find.byKey(const ValueKey('edit-photo')));
        await pumpFrames(t);
        expect(find.text(ProfileStrings.fromGallery), findsOne);
      },
    ),
    ('change password', (t) => _open(t, AppRoutes.changePassword)),
    (
      'change password, errors',
      (t) async {
        await _open(t, AppRoutes.changePassword);
        await _tapShown(t, find.byKey(const ValueKey('password-save')));
        await pumpFrames(t);
        expect(find.text(AuthStrings.passwordRequired), findsOne);
      },
    ),
    ('about', (t) => _open(t, AppRoutes.about)),
    ('summary', (t) => _open(t, AppRoutes.eventSummary('event-5'))),
    ('album', (t) => _open(t, AppRoutes.eventAlbum('event-1'))),
    ('calendar', (t) => _open(t, AppRoutes.calendar)),
    (
      'calendar, day with an event',
      (t) async {
        await _open(t, AppRoutes.calendar);
        await _tapShown(
          t,
          find.byKey(const ValueKey('calendar-day-2026-11-27')),
        );
        await pumpFrames(t);
        expect(find.byKey(const ValueKey('calendar-day-event-1')), findsOne);
      },
    ),
    ('my tasks', (t) => _open(t, AppRoutes.myTasks)),
    ('my balances', (t) => _open(t, AppRoutes.myBalances)),
    ('pending polls', (t) => _open(t, AppRoutes.pendingPolls)),
    ('my memories', (t) => _open(t, AppRoutes.myMemories)),
    (
      'splash',
      (t) async {
        await pumpFrames(t);
        expect(find.byType(SplashScreen), findsOneWidget);
      },
    ),
    (
      'login, session expired',
      (t) async {
        final auth = ProviderScope.containerOf(
          t.element(find.byType(Navigator).first),
        ).read(authRepositoryProvider) as FakeAuthRepository;
        await t.runAsync(auth.expireSession);
        await pumpFrames(t);
        expect(find.text(AuthStrings.sessionExpired), findsOne);
      },
    ),
    (
      'reset password, errors',
      (t) async {
        final auth = ProviderScope.containerOf(
          t.element(find.byType(Navigator).first),
        ).read(authRepositoryProvider) as FakeAuthRepository;
        auth.openResetLink('ece@ornek.com');
        await pumpFrames(t);
        await _tapShown(t, find.byKey(const ValueKey('password-save')));
        await pumpFrames(t);
        expect(find.text(AuthStrings.passwordRequired), findsOne);
      },
    ),
    (
      'login, reset link failed',
      (t) async {
        final auth = ProviderScope.containerOf(
          t.element(find.byType(Navigator).first),
        ).read(authRepositoryProvider) as FakeAuthRepository;
        await t.runAsync(auth.signOut);
        await pumpFrames(t);
        auth.openResetLink('kimse@ornek.com');
        await pumpFrames(t);
        expect(find.text(AuthStrings.resetLinkFailed), findsOne);
      },
    ),
    (
      'home, Öne Çıkanlar',
      (t) async {
        await t.ensureVisible(find.byKey(const ValueKey('highlight-calendar')));
        await pumpFrames(t, frames: 3);
      },
    ),
  ];

  for (final config in layoutConfigs) {
    group(config.name, () {
      for (final (name, open) in screens) {
        testWidgets(name, (tester) async {
          final signedOut = name == 'login' || name == 'sign up';
          final backend = TestBackend(
            sessions: name == 'splash' ? _NeverReadStore() : null,
          );
          if (name.contains('long name')) {
            final ece = backend.store.accountById('user-1')!;
            backend.store.update(
              FakeAccount(
                AppUser(
                  id: ece.user.id,
                  fullName:
                      'Ayşegül Karaosmanoğlu Büyükşahinoğulları '
                      'Abdurrahmanoğulları',
                  email: ece.user.email,
                ),
                ece.password,
              ),
            );
          }
          await pumpTestApp(
            tester,
            backend: backend,
            signedInAs: signedOut
                ? null
                : name.contains('Berk')
                ? 'berk@ornek.com'
                : name.contains('Mert')
                ? 'mert@ornek.com'
                : 'ece@ornek.com',
            overrides: [
              if (name.contains('Supabase'))
                capabilitiesProvider.overrideWithValue(Capabilities.limited),
              if (name.contains('no events'))
                myEventsProvider.overrideWith((ref) => Stream.value(const [])),
              if (name.contains('failed'))
                myEventsProvider.overrideWith(
                  (ref) => Stream.error(Exception('x')),
                ),
              if (name.contains('loading'))
                myEventsProvider.overrideWith(
                  (ref) => StreamController<Never>().stream,
                ),
            ],
            size: config.size,
            textScale: config.textScale,
            settle: !name.contains('loading') && name != 'splash',
          );
          await open(tester);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        });
      }
    });
  }
}
