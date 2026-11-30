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

/// Every flag off: only auth, profiles and events (the Supabase mode of
/// step 7a), for checking that hidden features leave no trace.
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

/// Fake backends without artificial delay, sharing one user store.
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

  /// The fixed "now" of the fake backends in widget tests.
  static final now = DateTime(2026, 11, 23, 10);

  /// A fresh in-memory backend; pass [auth] to use a custom auth fake, or
  /// [sessions] to give the default one a remembered session (a restart).
  /// [uiClockOffset] moves only the app's clock (not the seeds) forward.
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

/// Pumps the whole app on a phone-sized screen. With [signedInAs] (an
/// e-mail of a seeded user) the app starts signed in.
Future<TestBackend> pumpTestApp(
  WidgetTester tester, {
  TestBackend? backend,
  String? signedInAs,
  List<Override> overrides = const [],
  Size size = const Size(360, 780),
  double textScale = 1,
  bool settle = true,
}) async {
  // A tap that misses its widget fails the test instead of only warning.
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

/// Opens the profile from the header avatar of the shown tab.
Future<void> openProfile(WidgetTester tester) =>
    tapVisible(tester, find.byTooltip(ProfileStrings.title));

/// Signs out the way a user does: profile, "Çıkış yap", confirmed.
Future<void> signOutFromProfile(WidgetTester tester) async {
  await openProfile(tester);
  await tapVisible(tester, find.byKey(const ValueKey('profile-sign-out')));
  await tapVisible(
    tester,
    find.widgetWithText(TextButton, ProfileStrings.signOut),
  );
}

/// Switches to the seeded user [userId] with the debug user switcher; ends
/// on the home screen.
Future<void> switchUser(WidgetTester tester, String userId) async {
  await openProfile(tester);
  await tapVisible(tester, find.byKey(const ValueKey('profile-tile-switch')));
  await tapVisible(tester, find.byKey(ValueKey('switch-$userId')));
}

/// Scrolls [finder] into view, taps it and settles.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  // Lay out pending changes (e.g. entered text) before scrolling.
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder richTextContaining(String part) => find.byWidgetPredicate(
  (widget) => widget is RichText && widget.text.toPlainText().contains(part),
);

/// Pumps [frames] frames of [step] each: lets async work and finite
/// animations finish without pumpAndSettle, which never returns while a
/// repeating animation (a spinner, the story timer) runs.
Future<void> pumpFrames(
  WidgetTester tester, {
  int frames = 10,
  Duration step = const Duration(milliseconds: 100),
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

/// The phone sizes every touched screen is checked on: small, large, and
/// small with 1.3 text scale.
const layoutConfigs = [
  (name: '320x568', size: Size(320, 568), textScale: 1.0),
  (name: '411x891', size: Size(411, 891), textScale: 1.0),
  (name: '320x568 @1.3', size: Size(320, 568), textScale: 1.3),
];

/// Opens the create wizard the way a user does: the "Oluştur" tab, then
/// "Yeni etkinlik planla".
Future<void> openWizard(WidgetTester tester) async {
  await tapVisible(tester, find.byTooltip(HomeStrings.createEvent));
  await tapVisible(tester, find.byKey(const ValueKey('create-plan')));
}

/// The wizard's "İleri" (on the last step: "Etkinliği oluştur").
Future<void> wizardNext(WidgetTester tester) =>
    tapVisible(tester, find.byKey(const ValueKey('wizard-next')));

/// Taps "Etkinliği oluştur" and waits for the success checkmark and the
/// new event's page.
Future<void> wizardCreate(WidgetTester tester) async {
  await wizardNext(tester);
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

/// Opens the wizard directly on [step], filled from the template
/// [templateId] (with [title] and [invites] if given), every step reached.
/// Pumps a few frames, no settle.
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

/// From any step to the summary with "İleri" (the steps must be valid).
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

/// Navigates the app's router to [location] (like a push) and settles.
Future<void> pushRoute(WidgetTester tester, String location) async {
  await pushRouteNoSettle(tester, location);
  await tester.pumpAndSettle();
}

/// Pushes [location] without pumping (for screens with a running timer or
/// loading animation).
Future<void> pushRouteNoSettle(WidgetTester tester, String location) async {
  ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
      .read(routerProvider)
      .push(location);
}

/// Loads every font of the test asset bundle (Plus Jakarta Sans, Material
/// icons), so text is measured and drawn as on a device instead of with
/// the test font (where every glyph is one em wide). For tests that check
/// real text widths, and for the screenshot tool.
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
