@Tags(['screenshots'])
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/core/capabilities.dart';
import 'package:etkinlik_organizatoru/features/album/presentation/album_providers.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_repository.dart';
import 'package:etkinlik_organizatoru/features/auth/data/session_store.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:etkinlik_organizatoru/features/friends/presentation/friends_providers.dart';
import 'package:etkinlik_organizatoru/features/notifications/presentation/notifications_providers.dart';
import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/core/widgets/gradient_button.dart';
import 'package:etkinlik_organizatoru/core/widgets/user_avatar.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_wizard.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_strings.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_providers.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/expense.dart'
    show SplitType;
import 'package:etkinlik_organizatoru/features/expenses/domain/expense_draft.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/messages/domain/message.dart';
import 'package:etkinlik_organizatoru/features/messages/presentation/messages_strings.dart';
import 'package:etkinlik_organizatoru/features/profile/presentation/profile_strings.dart';
import 'package:etkinlik_organizatoru/features/search/presentation/search_strings.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

class _NeverReadStore extends InMemorySessionStore {
  @override
  Future<String?> readUserId() => Completer<String?>().future;
}

const _pixelRatio = 1.25;

const _longName = 'Ayşegül Karaosmanoğlu Büyükşahinoğulları';
const _longTitle = 'Karadeniz Yaylalarında Kamp ve Uzun Doğa Yürüyüşü Haftası';
const _longPlace =
    'Uzungöl Tabiat Parkı, Çaykara, Trabzon (otoparkın yanındaki büyük çayırlık alan)';

String? _eventId;

class _Shot {
  const _Shot(
    this.name, {
    this.user = 'ece@ornek.com',
    this.setup,
    this.overrides = const [],
    this.open,
    this.sessions,
  });

  final String name;

  final SessionStore? sessions;

  final String? user;
  final Future<void> Function(TestBackend backend)? setup;
  final List<Override> overrides;
  final Future<void> Function(WidgetTester tester)? open;
}

Future<void> _push(WidgetTester t, String location) async {
  await pushRouteNoSettle(t, location);
  await pumpFrames(t);
}

Future<void> _scrollToEnd(WidgetTester t) async {
  final scrollables = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  );
  final target = scrollables.evaluate().last;
  final position = (target as StatefulElement).state as ScrollableState;
  position.position.jumpTo(position.position.maxScrollExtent);
  await pumpFrames(t, frames: 4);
}

Future<void> _tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await pumpFrames(t, frames: 2);
  await t.tap(finder);
  await pumpFrames(t);
}

Future<void> _longSetup(TestBackend b) async {
  final user = await b.auth.signUp(
    fullName: _longName,
    email: 'uzun@ornek.com',
    password: 'gizli-sifre-123',
  );
  final event = await b.events.createEvent(
    EventDraft(
      title: _longTitle,
      description:
          'Sabah erkenden yola çıkıyoruz; çadırlar, uyku tulumları ve '
          'kamp ocağı paylaşılacak. Yağmur ihtimaline karşı yağmurluk '
          'getirmeyi unutmayın, gece sıcaklık 5 dereceye kadar düşebilir.',
      location: _longPlace,
      category: EventCategory.camp,
      budgetPerPerson: const Money(125050),
    ),
    userId: user.id,
  );
  _eventId = event.id;
  for (final (i, title) in const [
    'Dört kişilik çadır ve yedek çadır kazıkları',
    'Uyku tulumları',
    'Kamp ocağı ve iki tüp gaz',
    'Kahvaltılık: peynir, zeytin, domates, salatalık',
    'Termos çay',
    'İlk yardım çantası',
    'Fener ve yedek piller',
    'Çöp poşetleri',
    'Odun ve çıra',
    'Mangal kömürü',
    'Su (en az 20 litre)',
    'Masa örtüsü ve katlanır sandalyeler',
  ].indexed) {
    await b.tasks.addTask(
      event.id,
      TaskDraft(
        title: title,
        category: TaskCategory.values[i % TaskCategory.values.length],
        note: i == 0 ? 'Rüzgâra dayanıklı olsun, geçen sefer yıkıldı.' : null,
      ),
      userId: user.id,
    );
  }
  await b.expenses.addExpense(
    event.id,
    ExpenseDraft(
      title: 'Uzungöl yolu benzin ve köprü otoyol geçiş ücretleri',
      amount: const Money(1234567),
      payerId: user.id,
      splitType: SplitType.equal,
      participantIds: [user.id],
    ),
    userId: user.id,
  );
}

Future<void> _photoSetup(TestBackend b) async {
  final file = File('build/screenshots/avatar_source.png');
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 256, 320),
    Paint()..color = const Color(0xFFFFC98B),
  );
  canvas.drawCircle(
    const Offset(128, 130),
    70,
    Paint()..color = const Color(0xFF8A5A3C),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(256, 320);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  file
    ..createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
  final loaded = Completer<void>();
  UserAvatar.imageOf(file.absolute.path)!
      .resolve(ImageConfiguration.empty)
      .addListener(
        ImageStreamListener((_, _) {
          if (!loaded.isCompleted) loaded.complete();
        }),
      );
  await loaded.future;
  final ece = b.store.accountById('user-1')!;
  b.store.update(
    FakeAccount(
      ece.user.copyWith(avatarUrl: () => file.absolute.path),
      ece.password,
    ),
  );
}

Future<void> _profileEnd(WidgetTester t) async {
  await _push(t, AppRoutes.profile);
  await t.ensureVisible(find.byKey(const ValueKey('profile-sign-out')));
  await pumpFrames(t, frames: 4);
}

Future<void> _manySetup(TestBackend b) async {
  final ece = b.store.byEmail('ece@ornek.com')!.user;
  for (var i = 1; i <= 14; i++) {
    await b.events.createEvent(
      EventDraft(
        title: 'Hafta sonu buluşması $i',
        location: i.isEven ? 'Moda Sahili, Kadıköy' : null,
        category: EventCategory.values[i % EventCategory.values.length],
      ),
      userId: ece.id,
    );
  }
}

final _shots = <_Shot>[
  const _Shot('login', user: null),
  _Shot(
    'login_errors',
    user: null,
    open: (t) async {
      await t.enterText(find.byType(TextField).first, 'ece@');
      await _tap(t, find.byType(GradientButton));
    },
  ),
  _Shot('sign_up', user: null, open: (t) => _push(t, AppRoutes.signUp)),
  _Shot(
    'sign_up_end',
    user: null,
    open: (t) async {
      await _push(t, AppRoutes.signUp);
      await _scrollToEnd(t);
    },
  ),
  _Shot(
    'forgot_password',
    user: null,
    open: (t) => _push(t, AppRoutes.forgotPassword),
  ),

  _Shot('splash', user: null, sessions: _NeverReadStore()),
  _Shot(
    'login_session_expired',
    open: (t) async {
      final auth = ProviderScope.containerOf(
        t.element(find.byType(Navigator).first),
      ).read(authRepositoryProvider) as FakeAuthRepository;
      await t.runAsync(auth.expireSession);
      await pumpFrames(t);
    },
  ),

  const _Shot('home'),
  const _Shot('home_end', open: _scrollToEnd),
  _Shot(
    'home_loading',
    overrides: [
      myEventsProvider.overrideWith((ref) => StreamController<Never>().stream),
    ],
  ),
  _Shot(
    'home_error',
    overrides: [
      myEventsProvider.overrideWith((ref) => Stream.error(Exception('x'))),
    ],
  ),
  _Shot(
    'home_empty',
    overrides: [myEventsProvider.overrideWith((ref) => Stream.value(const []))],
  ),
  const _Shot('home_long', user: null, setup: _longSetup),
  const _Shot('home_mert', user: 'mert@ornek.com'),
  _Shot(
    'home_badges',
    user: 'mert@ornek.com',
    overrides: [
      unreadNotificationCountProvider.overrideWith((ref) => Stream.value(12)),
      friendsBadgeProvider.overrideWithValue(15),
    ],
  ),
  _Shot(
    'home_supabase_flags',
    user: 'mert@ornek.com',
    overrides: [
      capabilitiesProvider.overrideWithValue(Capabilities.supabase7b),
    ],
  ),
  _Shot(
    'friends_supabase_flags',
    overrides: [
      capabilitiesProvider.overrideWithValue(Capabilities.supabase7b),
    ],
    open: (t) => _tap(t, find.text(HomeStrings.navFriends)),
  ),
  _Shot(
    'events_mert',
    user: 'mert@ornek.com',
    open: (t) => _tap(t, find.text(HomeStrings.navEvents)),
  ),
  _Shot(
    'friends_badges',
    overrides: [friendsBadgeProvider.overrideWithValue(15)],
    open: (t) => _tap(t, find.text(HomeStrings.navFriends)),
  ),

  _Shot('profile', open: (t) => _push(t, AppRoutes.profile)),
  const _Shot('profile_end', open: _profileEnd),
  _Shot(
    'profile_middle',
    open: (t) async {
      await _push(t, AppRoutes.profile);
      await t.ensureVisible(find.text(ProfileStrings.about));
      await pumpFrames(t, frames: 3);
    },
  ),
  _Shot(
    'profile_photo',
    setup: _photoSetup,
    open: (t) => _push(t, AppRoutes.profile),
  ),
  _Shot(
    'profile_long',
    user: null,
    setup: _longSetup,
    open: (t) => _push(t, AppRoutes.profile),
  ),
  _Shot(
    'profile_no_events',
    overrides: [myEventsProvider.overrideWith((ref) => Stream.value(const []))],
    open: (t) async {
      await _push(t, AppRoutes.profile);
      await t.ensureVisible(find.byKey(const ValueKey('profile-plan-event')));
      await pumpFrames(t, frames: 3);
    },
  ),
  _Shot(
    'profile_loading',
    overrides: [
      myEventsProvider.overrideWith((ref) => StreamController<Never>().stream),
    ],
    open: (t) => _push(t, AppRoutes.profile),
  ),
  _Shot(
    'profile_error',
    overrides: [
      myEventsProvider.overrideWith((ref) => Stream.error(Exception('x'))),
    ],
    open: (t) => _push(t, AppRoutes.profile),
  ),
  _Shot(
    'profile_supabase_flags',
    overrides: [
      capabilitiesProvider.overrideWithValue(Capabilities.supabase7b),
    ],
    open: (t) => _push(t, AppRoutes.profile),
  ),
  _Shot(
    'profile_supabase_flags_end',
    overrides: [
      capabilitiesProvider.overrideWithValue(Capabilities.supabase7b),
    ],
    open: _profileEnd,
  ),
  _Shot(
    'profile_sign_out',
    open: (t) async {
      await _push(t, AppRoutes.profile);
      await _tap(t, find.byKey(const ValueKey('profile-sign-out')));
    },
  ),
  _Shot(
    'profile_code_sheet',
    open: (t) async {
      await _push(t, AppRoutes.profile);
      await _tap(t, find.byKey(const ValueKey('profile-tile-code')));
    },
  ),
  _Shot('edit_profile', open: (t) => _push(t, AppRoutes.editProfile)),
  _Shot(
    'edit_profile_photo',
    setup: _photoSetup,
    open: (t) => _push(t, AppRoutes.editProfile),
  ),
  _Shot(
    'edit_profile_error',
    open: (t) async {
      await _push(t, AppRoutes.editProfile);
      await t.enterText(find.byKey(const ValueKey('edit-name')), 'a' * 130);
      await pumpFrames(t, frames: 3);
    },
  ),
  _Shot(
    'edit_profile_supabase_flags',
    overrides: [
      capabilitiesProvider.overrideWithValue(Capabilities.supabase7b),
    ],
    open: (t) => _push(t, AppRoutes.editProfile),
  ),
  _Shot('change_password', open: (t) => _push(t, AppRoutes.changePassword)),
  _Shot(
    'change_password_errors',
    open: (t) async {
      await _push(t, AppRoutes.changePassword);
      await _tap(t, find.byKey(const ValueKey('password-save')));
    },
  ),
  _Shot('about', open: (t) => _push(t, AppRoutes.about)),
  _Shot(
    'create_header',
    open: (t) => _tap(t, find.text(HomeStrings.navCreate)),
  ),
  _Shot(
    'messages_header',
    open: (t) => _tap(t, find.text(HomeStrings.navMessages)),
  ),

  _Shot('events', open: (t) => _tap(t, find.text(HomeStrings.navEvents))),
  _Shot(
    'events_loading',
    overrides: [
      myEventsProvider.overrideWith((ref) => StreamController<Never>().stream),
    ],
    open: (t) => _tap(t, find.text(HomeStrings.navEvents)),
  ),
  _Shot(
    'events_error',
    overrides: [
      myEventsProvider.overrideWith((ref) => Stream.error(Exception('x'))),
    ],
    open: (t) => _tap(t, find.text(HomeStrings.navEvents)),
  ),
  _Shot(
    'events_empty',
    overrides: [myEventsProvider.overrideWith((ref) => Stream.value(const []))],
    open: (t) => _tap(t, find.text(HomeStrings.navEvents)),
  ),
  _Shot(
    'events_many',
    setup: _manySetup,
    open: (t) => _tap(t, find.text(HomeStrings.navEvents)),
  ),
  _Shot('join', open: (t) => _push(t, AppRoutes.joinEvent)),

  _Shot('event_detail', open: (t) => _push(t, AppRoutes.event('event-1'))),
  _Shot(
    'event_detail_end',
    open: (t) async {
      await _push(t, AppRoutes.event('event-1'));
      await _scrollToEnd(t);
    },
  ),
  _Shot(
    'event_detail_member',
    user: 'mert@ornek.com',
    open: (t) => _push(t, AppRoutes.event('event-1')),
  ),
  _Shot(
    'event_detail_finished',
    open: (t) => _push(t, AppRoutes.event('event-5')),
  ),
  _Shot(
    'event_detail_loading',
    overrides: [
      eventProvider.overrideWith((ref, id) => StreamController<Never>().stream),
    ],
    open: (t) => _push(t, AppRoutes.event('event-1')),
  ),
  _Shot(
    'event_detail_long',
    user: null,
    setup: _longSetup,
    open: (t) => _push(t, AppRoutes.event(_eventId!)),
  ),
  _Shot(
    'event_detail_long_end',
    user: null,
    setup: _longSetup,
    open: (t) async {
      await _push(t, AppRoutes.event(_eventId!));
      await _scrollToEnd(t);
    },
  ),
  _Shot('event_edit', open: (t) => _push(t, AppRoutes.editEvent('event-1'))),
  _Shot('poll', open: (t) => _push(t, AppRoutes.eventPoll('event-1'))),
  _Shot('poll_voting', open: (t) => _push(t, AppRoutes.eventPoll('event-2'))),
  _Shot('tasks', open: (t) => _push(t, AppRoutes.eventTasks('event-1'))),
  _Shot(
    'tasks_long',
    user: null,
    setup: _longSetup,
    open: (t) => _push(t, AppRoutes.eventTasks(_eventId!)),
  ),
  _Shot('expenses', open: (t) => _push(t, AppRoutes.eventExpenses('event-1'))),
  _Shot(
    'expenses_balances',
    open: (t) => _push(t, AppRoutes.eventExpenses('event-1', tab: 1)),
  ),
  _Shot(
    'expenses_settle',
    open: (t) => _push(t, AppRoutes.eventExpenses('event-1', tab: 2)),
  ),
  _Shot(
    'expenses_long',
    user: null,
    setup: _longSetup,
    open: (t) => _push(t, AppRoutes.eventExpenses(_eventId!)),
  ),
  _Shot('expense_new', open: (t) => _push(t, AppRoutes.newExpense('event-1'))),
  _Shot('album', open: (t) => _push(t, AppRoutes.eventAlbum('event-1'))),
  _Shot(
    'album_empty',
    user: null,
    setup: _longSetup,
    open: (t) => _push(t, AppRoutes.eventAlbum(_eventId!)),
  ),
  _Shot('summary', open: (t) => _push(t, AppRoutes.eventSummary('event-5'))),
  _Shot(
    'stories',
    open: (t) => _push(t, AppRoutes.eventMemoryStories('event-5')),
  ),
  _Shot(
    'stories_not_ready',
    open: (t) => _push(t, AppRoutes.eventMemoryStories('event-1')),
  ),
  _Shot('memories', open: (t) => _push(t, AppRoutes.memories)),
  _Shot(
    'viewer_error',
    overrides: [
      eventPhotosProvider.overrideWith(
        (ref, id) => Stream.error(StateError('x')),
      ),
    ],
    open: (t) => _push(t, AppRoutes.eventViewer('event-1')),
  ),
  _Shot(
    'summary_error',
    overrides: [
      eventPhotosProvider.overrideWith(
        (ref, id) => Stream.error(StateError('x')),
      ),
    ],
    open: (t) => _push(t, AppRoutes.eventSummary('event-5')),
  ),

  _Shot(
    'create',
    open: (t) => _tap(t, find.byTooltip(HomeStrings.createEvent)),
  ),
  _Shot(
    'create_end',
    open: (t) async {
      await _tap(t, find.byTooltip(HomeStrings.createEvent));
      await _scrollToEnd(t);
    },
  ),
  _Shot(
    'create_mid',
    open: (t) async {
      await _tap(t, find.byTooltip(HomeStrings.createEvent));
      await t.ensureVisible(find.byKey(const ValueKey('template-mangal')));
      await pumpFrames(t, frames: 3);
    },
  ),
  _Shot(
    'create_draft',
    open: (t) async {
      await openWizardAt(t, WizardStep.time, title: 'Yılbaşı kutlaması');
      await _tap(t, find.byKey(const ValueKey('wizard-close')));
      await _tap(t, find.text(CreateStrings.closeKeep));
      await _tap(t, find.byTooltip(HomeStrings.createEvent));
    },
  ),
  _Shot(
    'event_edit_form',
    open: (t) => _push(t, AppRoutes.editEvent('event-1')),
  ),
  _Shot('wizard_type', open: (t) => _push(t, AppRoutes.createEvent)),
  for (final step in WizardStep.values.skip(1))
    _Shot(
      'wizard_${step.name}',
      open: (t) => openWizardAt(
        t,
        step,
        title: 'Karadeniz Yaylalarında Uzun Bir Doğa Yürüyüşü Haftası',
      ),
    ),
  _Shot(
    'wizard_details_errors',
    open: (t) async {
      await openWizardAt(t, WizardStep.details, title: '');
      await _tap(t, find.byKey(const ValueKey('wizard-next')));
    },
  ),
  _Shot(
    'wizard_time_off',
    open: (t) async {
      await openWizardAt(t, WizardStep.time);
      await _tap(t, find.byKey(const ValueKey('wizard-poll-switch')));
    },
  ),
  _Shot(
    'wizard_tasks_end',
    open: (t) async {
      await openWizardAt(t, WizardStep.tasks);
      await _scrollToEnd(t);
    },
  ),
  _Shot(
    'wizard_summary_end',
    open: (t) async {
      await openWizardAt(t, WizardStep.summary);
      await _scrollToEnd(t);
    },
  ),
  _Shot(
    'wizard_task_sheet',
    open: (t) async {
      await openWizardAt(t, WizardStep.tasks);
      await _tap(t, find.byKey(const ValueKey('wizard-add-task')));
    },
  ),
  _Shot(
    'wizard_close_dialog',
    open: (t) async {
      await openWizardAt(t, WizardStep.details);
      await _tap(t, find.byKey(const ValueKey('wizard-close')));
    },
  ),
  _Shot(
    'wizard_success',
    open: (t) async {
      await openWizardAt(t, WizardStep.summary);
      await t.tap(find.byKey(const ValueKey('wizard-next')));
      await pumpFrames(t, frames: 5);
    },
  ),

  _Shot('friends', open: (t) => _tap(t, find.text(HomeStrings.navFriends))),
  _Shot(
    'friends_requests',
    user: 'berk@ornek.com',
    open: (t) async {
      await _tap(t, find.text(HomeStrings.navFriends));
    },
  ),
  _Shot('friend_detail', open: (t) => _push(t, AppRoutes.friend('user-2'))),
  _Shot(
    'friends_section_requests',
    open: (t) async {
      await _tap(t, find.text(HomeStrings.navFriends));
      await _tap(t, find.byKey(const ValueKey('friends-section-1')));
    },
  ),
  _Shot(
    'friends_section_discover',
    open: (t) async {
      await _tap(t, find.text(HomeStrings.navFriends));
      await _tap(t, find.byKey(const ValueKey('friends-section-2')));
    },
  ),
  _Shot(
    'friends_groups',
    open: (t) async {
      await _tap(t, find.text(HomeStrings.navFriends));
      await _tap(t, find.byKey(const ValueKey('friends-filter-groups')));
    },
  ),
  _Shot(
    'friends_empty',
    user: null,
    setup: (b) async {
      await b.auth.signUp(
        fullName: 'Yeni Kişi',
        email: 'yeni@ornek.com',
        password: 'gizli-sifre-123',
      );
    },
    open: (t) => _tap(t, find.text(HomeStrings.navFriends)),
  ),
  _Shot(
    'friends_favorite',
    open: (t) async {
      await _tap(t, find.text(HomeStrings.navFriends));
      await _tap(t, find.byKey(const ValueKey('favorite-user-3')));
    },
  ),
  _Shot(
    'add_friend_sheet',
    open: (t) async {
      await _tap(t, find.text(HomeStrings.navFriends));
      await _tap(t, find.byKey(const ValueKey('friends-add')));
    },
  ),
  _Shot(
    'add_friend_sheet_error',
    open: (t) async {
      await _tap(t, find.text(HomeStrings.navFriends));
      await _tap(t, find.byKey(const ValueKey('friends-add')));
      await t.enterText(find.byKey(const ValueKey('friend-code-input')), 'ABC');
      await _tap(t, find.byKey(const ValueKey('friend-code-send')));
    },
  ),
  _Shot(
    'group_editor',
    open: (t) async {
      await _tap(t, find.text(HomeStrings.navFriends));
      await _tap(t, find.byKey(const ValueKey('friends-filter-groups')));
      await _tap(t, find.byKey(const ValueKey('group-group-1')));
    },
  ),
  _Shot(
    'invite_sheet',
    setup: (b) async {
      await b.events.createEvent(
        EventDraft(title: 'Bahçe mangalı', category: EventCategory.picnic),
        userId: 'user-1',
      );
    },
    open: (t) async {
      await _tap(t, find.text(HomeStrings.navFriends));
      await _tap(t, find.byKey(const ValueKey('invite-user-2')));
    },
  ),
  _Shot('blocked_empty', open: (t) => _push(t, AppRoutes.blockedUsers)),
  _Shot(
    'blocked_people',
    setup: (b) async {
      for (final id in ['user-2', 'user-9']) {
        b.social.update((g) => g.block('user-1', id, TestBackend.now));
      }
    },
    open: (t) => _push(t, AppRoutes.blockedUsers),
  ),
  _Shot(
    'messages_unread',
    open: (t) async {
      await _push(t, AppRoutes.messages);
      await _tap(t, find.byKey(const ValueKey('conversations-unread')));
    },
  ),
  _Shot('messages', open: (t) => _push(t, AppRoutes.messages)),
  _Shot(
    'new_message_sheet',
    open: (t) async {
      await _push(t, AppRoutes.messages);
      await _tap(t, find.byTooltip(MessagesStrings.newMessage));
    },
  ),
  _Shot(
    'chat',
    open: (t) =>
        _push(t, AppRoutes.chat(Conversation.idFor('user-1', 'user-2'))),
  ),
  _Shot(
    'chat_sent',
    setup: (b) => b.messages.send(
      Conversation.idFor('user-1', 'user-2'),
      'Pikniğe geliyor musun?',
      userId: 'user-1',
    ),
    open: (t) =>
        _push(t, AppRoutes.chat(Conversation.idFor('user-1', 'user-2'))),
  ),
  _Shot(
    'chat_seen_long_word',
    setup: (b) async {
      final id = Conversation.idFor('user-1', 'user-2');
      await b.messages.send(id, 'a' * 300, userId: 'user-1');
      await b.messages.send(id, 'Pikniğe geliyor musun?', userId: 'user-1');
      await b.messages.markRead(id, userId: 'user-2');
    },
    open: (t) =>
        _push(t, AppRoutes.chat(Conversation.idFor('user-1', 'user-2'))),
  ),
  _Shot(
    'messages_mert_unread',
    user: 'mert@ornek.com',
    setup: (b) => b.messages.send(
      Conversation.idFor('user-1', 'user-2'),
      'Pikniğe geliyor musun?',
      userId: 'user-1',
    ),
    open: (t) => _push(t, AppRoutes.messages),
  ),

  _Shot('notifications', open: (t) => _push(t, AppRoutes.notifications)),
  _Shot(
    'notifications_empty',
    user: null,
    setup: _longSetup,
    open: (t) => _push(t, AppRoutes.notifications),
  ),
  _Shot('search', open: (t) => _push(t, AppRoutes.search)),
  _Shot(
    'search_results',
    open: (t) async {
      await _push(t, AppRoutes.search);
      await t.enterText(find.byType(TextField), 'pi');
      await pumpFrames(t);
    },
  ),
  _Shot(
    'search_no_results',
    open: (t) async {
      await _push(t, AppRoutes.search);
      await t.enterText(find.byType(TextField), 'zzzz');
      await pumpFrames(t);
    },
  ),
  _Shot(
    'search_filters',
    open: (t) async {
      await _push(t, AppRoutes.search);
      await _tap(t, find.byTooltip(SearchStrings.filters));
    },
  ),

  _Shot(
    'home_highlights',
    open: (t) async {
      await t.ensureVisible(find.byKey(const ValueKey('highlight-calendar')));
      await pumpFrames(t, frames: 3);
    },
  ),
  _Shot(
    'home_highlights_supabase_flags',
    overrides: [
      capabilitiesProvider.overrideWithValue(Capabilities.supabase7b),
    ],
    open: (t) async {
      await t.ensureVisible(find.byKey(const ValueKey('highlight-calendar')));
      await pumpFrames(t, frames: 3);
    },
  ),
  _Shot('calendar', open: (t) => _push(t, AppRoutes.calendar)),
  _Shot(
    'calendar_day',
    open: (t) async {
      await _push(t, AppRoutes.calendar);
      await _tap(t, find.byKey(const ValueKey('calendar-day-2026-11-27')));
    },
  ),
  _Shot(
    'calendar_end',
    open: (t) async {
      await _push(t, AppRoutes.calendar);
      await _scrollToEnd(t);
    },
  ),
  _Shot(
    'calendar_next_month',
    open: (t) async {
      await _push(t, AppRoutes.calendar);
      await _tap(t, find.byKey(const ValueKey('calendar-next')));
    },
  ),
  _Shot('my_tasks', open: (t) => _push(t, AppRoutes.myTasks)),
  _Shot(
    'my_tasks_long',
    user: null,
    setup: _longSetup,
    open: (t) => _push(t, AppRoutes.myTasks),
  ),
  _Shot('my_balances', open: (t) => _push(t, AppRoutes.myBalances)),
  _Shot(
    'my_balances_mert',
    user: 'mert@ornek.com',
    open: (t) => _push(t, AppRoutes.myBalances),
  ),
  _Shot('pending_polls', open: (t) => _push(t, AppRoutes.pendingPolls)),
  _Shot(
    'pending_polls_empty',
    user: 'berk@ornek.com',
    open: (t) => _push(t, AppRoutes.pendingPolls),
  ),
  _Shot('my_memories', open: (t) => _push(t, AppRoutes.myMemories)),
  _Shot(
    'my_memories_empty',
    user: null,
    setup: _longSetup,
    open: (t) => _push(t, AppRoutes.myMemories),
  ),
];

Future<void> _capture(WidgetTester tester, String fileName) async {
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  final physical = tester.view.physicalSize;
  await tester.runAsync(() async {
    final image = await layer.toImage(
      Offset.zero & physical,
      pixelRatio: _pixelRatio / tester.view.devicePixelRatio,
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('build/screenshots/$fileName.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(loadAppFonts);

  final only = (Platform.environment['SCREENSHOT_ONLY'] ?? '')
      .split(',')
      .where((part) => part.isNotEmpty)
      .toList();
  final shots = [
    for (final shot in _shots)
      if (only.isEmpty || only.any(shot.name.contains)) shot,
  ];

  for (final config in layoutConfigs) {
    final suffix = config.name.replaceAll(' @', '_x').replaceAll('.', '');
    testWidgets('screenshots $suffix', (tester) async {
      for (final shot in shots) {
        final name = '${shot.name}_$suffix';
        _eventId = null;
        final backend = TestBackend(sessions: shot.sessions);
        if (shot.setup case final setup?) {
          await tester.runAsync(() => setup(backend));
        }
        await pumpTestApp(
          tester,
          backend: backend,
          signedInAs: shot.user,
          overrides: shot.overrides,
          size: config.size,
          textScale: config.textScale,
          settle: false,
        );
        await pumpFrames(tester);
        try {
          if (shot.open case final open?) await open(tester);
          await pumpFrames(tester, frames: 6);
          await _capture(tester, name);
        } catch (error) {
          // ignore: avoid_print
          print('FAILED $name: $error');
        }
        for (
          Object? e = tester.takeException();
          e != null;
          e = tester.takeException()
        ) {
          // ignore: avoid_print
          print('LAYOUT $name: ${e.toString().split('\n').first}');
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 6));
      }
    });
  }
}
