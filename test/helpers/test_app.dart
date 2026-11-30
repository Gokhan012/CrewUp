import 'dart:convert';
import 'dart:math';

import 'package:etkinlik_organizatoru/app/app.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_repository.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_user_store.dart';
import 'package:etkinlik_organizatoru/features/auth/data/session_store.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/auth_providers.dart';
import 'package:etkinlik_organizatoru/features/events/data/fake_event_repository.dart';
import 'package:etkinlik_organizatoru/app/router.dart';
import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_template.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_wizard.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_wizard_controller.dart';
import 'package:etkinlik_organizatoru/core/capabilities.dart';
import 'package:etkinlik_organizatoru/core/clock.dart';
import 'package:etkinlik_organizatoru/features/album/data/fake_photo_repository.dart';
import 'package:etkinlik_organizatoru/features/album/presentation/album_providers.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_providers.dart';
import 'package:etkinlik_organizatoru/features/expenses/data/fake_expense_repository.dart';
import 'package:etkinlik_organizatoru/features/expenses/presentation/expenses_providers.dart';
import 'package:etkinlik_organizatoru/features/notifications/data/fake_notification_repository.dart';
import 'package:etkinlik_organizatoru/features/notifications/data/fake_notification_store.dart';
import 'package:etkinlik_organizatoru/features/notifications/presentation/notifications_providers.dart';
import 'package:etkinlik_organizatoru/features/poll/data/fake_poll_repository.dart';
import 'package:etkinlik_organizatoru/features/search/presentation/search_providers.dart';
import 'package:etkinlik_organizatoru/features/poll/presentation/poll_providers.dart';
import 'package:etkinlik_organizatoru/features/tasks/data/fake_task_repository.dart';
import 'package:etkinlik_organizatoru/features/tasks/presentation/tasks_providers.dart';
import 'package:etkinlik_organizatoru/features/memory_stories/presentation/memory_stories_providers.dart';
import 'package:etkinlik_organizatoru/features/friends/data/fake_friend_repository.dart';
import 'package:etkinlik_organizatoru/features/friends/data/fake_social_store.dart';
import 'package:etkinlik_organizatoru/features/friends/presentation/friends_providers.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/messages/data/fake_message_repository.dart';
import 'package:etkinlik_organizatoru/features/messages/presentation/messages_providers.dart';
import 'package:etkinlik_organizatoru/features/profile/presentation/profile_strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

const eventsOnlyCapabilities = Capabilities(
  poll: false,
  tasks: false,
  expenses: false,
  album: false,
  summary: false,
  memoryStories: false,
  notifications: false,
  friends: false,
  avatarPhotos: false,
);

class TestBackend {
  TestBackend._(
    this.store,
    this.auth,
    this.events,
    this.poll,
    this.tasks,
    this.expenses,
    this.photos,
    this.notificationStore,
    this.notifications,
    this.uiClockOffset,
    this.social,
    this.friends,
    this.messages,
  );

  static final now = DateTime(2026, 11, 23, 10);

  factory TestBackend({
    FakeAuthRepository? auth,
    SessionStore? sessions,
    Duration uiClockOffset = Duration.zero,
  }) {
    final store = FakeUserStore();
    final notificationStore = FakeNotificationStore(seedAt: now);
    final events = FakeEventRepository(
      users: store,
      delay: Duration.zero,
      random: Random(1),
      clock: () => now,
      notifications: notificationStore,
    );
    final social = FakeSocialStore(clock: () => now);
    return TestBackend._(
      store,
      auth ??
          FakeAuthRepository(
            delay: Duration.zero,
            store: store,
            sessions: sessions,
          ),
      events,
      FakePollRepository(events: events, delay: Duration.zero),
      FakeTaskRepository(events: events, delay: Duration.zero),
      FakeExpenseRepository(events: events, delay: Duration.zero),
      FakePhotoRepository(events: events, delay: Duration.zero),
      notificationStore,
      FakeNotificationRepository(
        store: notificationStore,
        clock: () => now,
        delay: Duration.zero,
      ),
      uiClockOffset,
      social,
      FakeFriendRepository(
        social: social,
        events: events,
        users: store,
        delay: Duration.zero,
      ),
      FakeMessageRepository(social: social, users: store, delay: Duration.zero),
    );
  }

  final FakeUserStore store;
  final FakeAuthRepository auth;
  final FakeEventRepository events;
  final FakePollRepository poll;
  final FakeTaskRepository tasks;
  final FakeExpenseRepository expenses;
  final FakePhotoRepository photos;
  final FakeNotificationStore notificationStore;
  final FakeNotificationRepository notifications;
  final Duration uiClockOffset;
  final FakeSocialStore social;
  final FakeFriendRepository friends;
  final FakeMessageRepository messages;

  List<Override> get overrides => [
    fakeUserStoreProvider.overrideWithValue(store),
    authRepositoryProvider.overrideWithValue(auth),
    fakeProfileDelayProvider.overrideWithValue(Duration.zero),
    fakeEventRepositoryProvider.overrideWithValue(events),
    pollRepositoryProvider.overrideWithValue(poll),
    taskRepositoryProvider.overrideWithValue(tasks),
    expenseRepositoryProvider.overrideWithValue(expenses),
    photoRepositoryProvider.overrideWithValue(photos),
    clockProvider.overrideWithValue(() => now.add(uiClockOffset)),
    memoryStoryAnimationsProvider.overrideWithValue(false),
    fakeNotificationStoreProvider.overrideWithValue(notificationStore),
    notificationRepositoryProvider.overrideWithValue(notifications),
    searchDebounceProvider.overrideWithValue(Duration.zero),
    fakeSocialStoreProvider.overrideWithValue(social),
    friendRepositoryProvider.overrideWithValue(friends),
    messageRepositoryProvider.overrideWithValue(messages),
  ];
}

Future<TestBackend> pumpTestApp(
  WidgetTester tester, {
  TestBackend? backend,
  String? signedInAs,
  List<Override> overrides = const [],
  Size size = const Size(360, 780),
  double textScale = 1,
  bool settle = true,
}) async {
  WidgetController.hitTestWarningShouldBeFatal = true;
  await initializeDateFormatting('tr_TR');
  final b = backend ?? TestBackend();
  if (signedInAs != null) {
    await tester.runAsync(
      () => b.auth.signIn(email: signedInAs, password: fakeSeedPassword),
    );
  }
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...b.overrides, ...overrides],
      child: const EtkinlikApp(),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return b;
}

Future<void> openProfile(WidgetTester tester) =>
    tapVisible(tester, find.byTooltip(ProfileStrings.title));

Future<void> signOutFromProfile(WidgetTester tester) async {
  await openProfile(tester);
  await tapVisible(tester, find.byKey(const ValueKey('profile-sign-out')));
  await tapVisible(
    tester,
    find.widgetWithText(TextButton, ProfileStrings.signOut),
  );
}

Future<void> switchUser(WidgetTester tester, String userId) async {
  await openProfile(tester);
  await tapVisible(tester, find.byKey(const ValueKey('profile-tile-switch')));
  await tapVisible(tester, find.byKey(ValueKey('switch-$userId')));
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder richTextContaining(String part) => find.byWidgetPredicate(
  (widget) => widget is RichText && widget.text.toPlainText().contains(part),
);

Future<void> pumpFrames(
  WidgetTester tester, {
  int frames = 10,
  Duration step = const Duration(milliseconds: 100),
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

const layoutConfigs = [
  (name: '320x568', size: Size(320, 568), textScale: 1.0),
  (name: '411x891', size: Size(411, 891), textScale: 1.0),
  (name: '320x568 @1.3', size: Size(320, 568), textScale: 1.3),
];

Future<void> openWizard(WidgetTester tester) async {
  await tapVisible(tester, find.byTooltip(HomeStrings.createEvent));
  await tapVisible(tester, find.byKey(const ValueKey('create-plan')));
}

Future<void> wizardNext(WidgetTester tester) =>
    tapVisible(tester, find.byKey(const ValueKey('wizard-next')));

Future<void> wizardCreate(WidgetTester tester) async {
  await wizardNext(tester);
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

Future<void> openWizardAt(
  WidgetTester tester,
  WizardStep step, {
  String templateId = 'surprise-birthday',
  String? title,
  List<String> invites = const ['user-2', 'user-3'],
}) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(Navigator).first),
  );
  container
      .read(createWizardProvider.notifier)
      .update(
        (_) => WizardDraft.scratch
            .applyTemplate(
              createTemplates.firstWhere((t) => t.id == templateId),
              TestBackend.now,
            )
            .copyWith(
              step: step,
              furthest: WizardStep.summary,
              title: title,
              inviteIds: invites,
              location: 'Moda Sahili, Kadıköy',
            ),
      );
  container.read(routerProvider).push(AppRoutes.createEvent);
  await pumpFrames(tester);
}

Future<void> wizardToSummary(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    if (find
        .byKey(const ValueKey('wizard-step-summary'))
        .evaluate()
        .isNotEmpty) {
      return;
    }
    await wizardNext(tester);
  }
}

Future<void> pushRoute(WidgetTester tester, String location) async {
  await pushRouteNoSettle(tester, location);
  await tester.pumpAndSettle();
}

Future<void> pushRouteNoSettle(WidgetTester tester, String location) async {
  ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
      .read(routerProvider)
      .push(location);
}

Future<void> loadAppFonts() async {
  final manifest = json.decode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}
