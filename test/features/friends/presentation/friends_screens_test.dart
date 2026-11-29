import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/core/capabilities.dart';
import 'package:etkinlik_organizatoru/core/core_strings.dart';
import 'package:etkinlik_organizatoru/core/share.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_wizard.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_strings.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_wizard_controller.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_wizard_screen.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:etkinlik_organizatoru/features/friends/domain/friend_groups.dart';
import 'package:etkinlik_organizatoru/features/friends/domain/friendship.dart';
import 'package:etkinlik_organizatoru/features/friends/presentation/friends_providers.dart';
import 'package:etkinlik_organizatoru/features/friends/presentation/friends_strings.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/messages/presentation/chat_screen.dart';
import 'package:etkinlik_organizatoru/features/messages/presentation/messages_strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

// Seed (fake_social_store.dart): Ece is friends with Mert and Selin (both
// in her group "Piknik ekibi"), Berk asked her, she asked Can; Mert's last
// message to her is unread. Zeynep has two mutual friends with her.

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _inRow(String key, Finder finder) =>
    find.descendant(of: _key(key), matching: finder);

Future<TestBackend> _openFriends(
  WidgetTester tester, {
  String? user = 'ece@ornek.com',
  TestBackend? backend,
  List<Object> overrides = const [],
}) async {
  final b = await pumpTestApp(
    tester,
    backend: backend,
    signedInAs: user,
    overrides: overrides.cast(),
  );
  await tapVisible(tester, find.text(HomeStrings.navFriends));
  return b;
}

Future<void> _section(WidgetTester tester, int index) =>
    tapVisible(tester, _key('friends-section-$index'));

Future<void> _confirm(WidgetTester tester, String action) => tapVisible(
  tester,
  find.descendant(of: find.byType(AlertDialog), matching: find.text(action)),
);

void main() {
  testWidgets('tab badges: 1 request, 1 unread message', (tester) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    for (final label in [HomeStrings.navFriends, HomeStrings.navMessages]) {
      final badge = _key('tab-badge-$label');
      expect(
        find.descendant(of: badge, matching: find.text('1')),
        findsOne,
        reason: label,
      );
    }
  });

  testWidgets('hub: header actions and three sections', (tester) async {
    await _openFriends(tester);
    for (final key in ['friends-add', 'friends-menu']) {
      expect(_key(key), findsOneWidget, reason: key);
    }
    // Messages have their own tab; request count on the section.
    expect(_key('friends-messages'), findsNothing);
    expect(find.text(FriendsStrings.myFriendsCount(2)), findsOneWidget);
    expect(_inRow('friends-section-1', find.text('1')), findsOneWidget);

    expect(_key('friend-user-2'), findsOneWidget);
    expect(
      _inRow('friend-user-2', find.textContaining(' ortak etkinlik · Son: ')),
      findsOneWidget,
    );

    await _section(tester, 1);
    expect(_key('incoming-user-4'), findsOneWidget);
    expect(_key('outgoing-user-8'), findsOneWidget);

    await _section(tester, 2);
    expect(
      _inRow('suggestion-user-5', find.text('Mert ve Selin ortak arkadaşın')),
      findsOneWidget,
    );
    // Only name, avatar and mutual-friend info: no e-mail anywhere.
    expect(find.textContaining('@ornek.com'), findsNothing);
  });

  testWidgets('favorites are pinned on top', (tester) async {
    await _openFriends(tester);
    double top(String id) => tester.getTopLeft(_key('friend-$id')).dy;
    expect(top('user-2'), lessThan(top('user-3'))); // Mert, Selin by name
    await tapVisible(tester, _key('favorite-user-3'));
    expect(top('user-3'), lessThan(top('user-2')));
    await tapVisible(tester, _key('friends-filter-favorites'));
    expect(_key('friend-user-2'), findsNothing);
    expect(_key('friend-user-3'), findsOneWidget);
  });

  testWidgets('decline and cancel can be undone; accept works', (tester) async {
    final b = await _openFriends(tester);
    await _section(tester, 1);

    // Reddet, then "Geri al": the request stays.
    await tapVisible(
      tester,
      _inRow('incoming-user-4', find.text(FriendsStrings.decline)),
    );
    expect(_key('incoming-user-4'), findsNothing);
    await tapVisible(tester, find.text(FriendsStrings.undo));
    expect(_key('incoming-user-4'), findsOneWidget);
    expect(b.social.graph.incoming('user-1'), hasLength(1));

    // İptal without undo: gone once the snack bar closes.
    await tapVisible(
      tester,
      _inRow('outgoing-user-8', find.text(FriendsStrings.cancel)),
    );
    expect(_key('outgoing-user-8'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    // The request is withdrawn after the snack bar has closed.
    await tester.pump();
    await tester.pumpAndSettle();
    expect(b.social.graph.outgoing('user-1'), isEmpty);
    expect(_key('outgoing-user-8'), findsNothing);

    await tapVisible(
      tester,
      _inRow('incoming-user-4', find.text(FriendsStrings.accept)),
    );
    expect(b.social.graph.areFriends('user-1', 'user-4'), isTrue);
    expect(find.text(FriendsStrings.noRequests), findsOneWidget);
  });

  testWidgets('add by friend code, with a message for each problem', (
    tester,
  ) async {
    final b = await _openFriends(tester);
    b.social.update((g) => g.block('user-1', 'user-9', TestBackend.now));
    await tapVisible(tester, _key('friends-add'));
    expect(
      find.text(FriendCode.display(FriendCode.forUser('user-1'))),
      findsOneWidget,
    );

    Future<void> send(String code) async {
      await tester.enterText(_key('friend-code-input'), code);
      await tapVisible(tester, _key('friend-code-send'));
    }

    final cases = {
      'ABC': const InvalidFriendCode(),
      FriendCode.forUser('user-1'): const OwnFriendCode(),
      FriendCode.forUser('user-2'): const AlreadyFriends(),
      FriendCode.forUser('user-9'): const FriendBlocked(),
      'AAAAAAAA': const FriendCodeNotFound(),
    };
    for (final MapEntry(key: code, value: failure) in cases.entries) {
      await send(code);
      expect(find.text(FriendsStrings.failure(failure)), findsOneWidget);
    }
    // Zeynep's code, typed in lower case with a space.
    final zeynep = FriendCode.forUser('user-5');
    await send(
      '${zeynep.substring(0, 4).toLowerCase()} ${zeynep.substring(4)}',
    );
    expect(_key('friend-code-success'), findsOneWidget);
    expect(b.social.graph.outgoing('user-1').map((f) => f.addresseeId), [
      'user-8',
      'user-5',
    ]);
  });

  testWidgets('invite a friend to my events, results per event', (
    tester,
  ) async {
    final backend = TestBackend();
    late final String bbq;
    await tester.runAsync(() async {
      bbq = (await backend.events.createEvent(
        EventDraft(title: 'Bahçe mangalı', category: EventCategory.picnic),
        userId: 'user-1',
      )).id;
    });
    await _openFriends(tester, backend: backend);
    await tapVisible(tester, _key('invite-user-2'));
    // Mert is already in the picnic: only the new event is offered.
    expect(_key('invite-event-event-1'), findsNothing);
    await tapVisible(tester, _key('invite-event-$bbq'));
    await tapVisible(tester, _key('invite-send'));
    expect(find.text(FriendsStrings.invitedTo('Bahçe mangalı')), findsOne);
    final mert = backend.events
        .membersOf(bbq)
        .singleWhere((m) => m.userId == 'user-2');
    expect(mert.rsvp, Rsvp.pending);
  });

  testWidgets('groups: create one, then pick it in the wizard', (tester) async {
    final b = await _openFriends(tester);
    await tapVisible(tester, _key('friends-filter-groups'));
    expect(_key('group-group-1'), findsOneWidget);

    await tapVisible(tester, _key('group-new'));
    await tester.enterText(_key('group-name'), 'Kahve ekibi');
    await tapVisible(tester, _key('group-member-user-2'));
    await tapVisible(tester, _key('group-save'));
    final groups = b.social.graph.groupsOf('user-1');
    expect(groups.map((g) => g.name), ['Kahve ekibi', 'Piknik ekibi']);
    expect(groups.first.memberIds, ['user-2']);

    // The wizard's friends step: one tap selects the whole group.
    await openWizardAt(tester, WizardStep.people, invites: const []);
    await tapVisible(tester, _key('pick-group-group-1'));
    expect(find.text(CreateStrings.chosenCount(2)), findsOneWidget);
  });

  testWidgets('hide a suggestion and restore it', (tester) async {
    final b = await _openFriends(tester);
    await _section(tester, 2);
    await tapVisible(tester, _key('hide-user-5'));
    expect(_key('suggestion-user-5'), findsNothing);
    expect(b.social.graph.hiddenOf('user-1'), {'user-5'});
    await tapVisible(tester, _key('show-hidden'));
    expect(_key('suggestion-user-5'), findsOneWidget);
  });

  testWidgets('add from suggestions, then undo', (tester) async {
    await _openFriends(tester);
    await _section(tester, 2);
    await tapVisible(
      tester,
      _inRow('suggestion-user-5', find.text(FriendsStrings.add)),
    );
    expect(
      _inRow('suggestion-user-5', find.text(FriendsStrings.requested)),
      findsOneWidget,
    );
    await tapVisible(
      tester,
      _inRow('suggestion-user-5', find.text(FriendsStrings.requested)),
    );
    expect(
      _inRow('suggestion-user-5', find.text(FriendsStrings.add)),
      findsOneWidget,
    );
  });

  testWidgets('no local match: search all users by name', (tester) async {
    await _openFriends(tester);
    await tester.enterText(_key('friends-search'), 'zey');
    await tester.pumpAndSettle();
    expect(find.text(FriendsStrings.noMatch), findsOneWidget);
    await tapVisible(tester, _key('search-users'));
    expect(
      _inRow('user-user-5', find.text(FriendsStrings.mutualCount(2))),
      findsOneWidget,
    );
    await tapVisible(
      tester,
      _inRow('user-user-5', find.text(FriendsStrings.add)),
    );
    expect(
      _inRow('user-user-5', find.text(FriendsStrings.requested)),
      findsOneWidget,
    );
  });

  testWidgets('detail: shared events, mutual friends, unfriend', (
    tester,
  ) async {
    final b = await _openFriends(tester);
    await tapVisible(tester, find.text('Mert Kaya'));
    expect(_key('shared-event-1'), findsOneWidget);
    expect(_key('mutual-user-3'), findsOneWidget);
    // A mutual friend who is my friend opens their page.
    await tapVisible(tester, _key('mutual-user-3'));
    expect(find.text('Selin Aydın'), findsWidgets);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tapVisible(tester, _key('detail-unfriend'));
    await _confirm(tester, FriendsStrings.unfriend);
    expect(b.social.graph.areFriends('user-1', 'user-2'), isFalse);
    // Also out of the group.
    expect(b.social.graph.groupsOf('user-1').single.memberIds, ['user-3']);
  });

  testWidgets('"Etkinlik planla" starts the wizard with the friend', (
    tester,
  ) async {
    await _openFriends(tester);
    await tapVisible(tester, find.text('Mert Kaya'));
    await tapVisible(tester, _key('detail-plan'));
    expect(find.byType(CreateWizardScreen), findsOneWidget);
    final draft = ProviderScope.containerOf(
      tester.element(find.byType(CreateWizardScreen)),
    ).read(createWizardProvider)!;
    expect(draft.inviteIds, ['user-2']);
  });

  testWidgets('"Mesaj gönder" opens the existing conversation', (tester) async {
    await _openFriends(tester);
    await tapVisible(tester, _key('message-user-3'));
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(find.text('Gördüm, pastayı ben alıyorum.'), findsOneWidget);
  });

  testWidgets('block, then unblock from "Engellenenler"', (tester) async {
    final b = await _openFriends(tester);
    await tapVisible(tester, find.text('Selin Aydın'));
    await tapVisible(tester, _key('detail-block'));
    await _confirm(tester, FriendsStrings.block);
    expect(_key('friend-user-3'), findsNothing);
    expect(b.social.graph.canMessage('user-1', 'user-3'), isFalse);

    await tapVisible(tester, _key('friends-menu'));
    await tapVisible(tester, find.text(FriendsStrings.blockedList));
    expect(_key('blocked-user-3'), findsOneWidget);
    await tapVisible(
      tester,
      _inRow('blocked-user-3', find.text(FriendsStrings.unblock)),
    );
    await _confirm(tester, FriendsStrings.unblock);
    expect(_key('blocked-user-3'), findsNothing);
    expect(find.text(FriendsStrings.noBlocked), findsOneWidget);
    // The friendship does not come back.
    expect(b.social.graph.areFriends('user-1', 'user-3'), isFalse);
  });

  testWidgets('no friends: add and share-code buttons', (tester) async {
    final shared = <String>[];
    final backend = TestBackend();
    await tester.runAsync(
      () => backend.auth.signUp(
        fullName: 'Yeni Kişi',
        email: 'yeni@ornek.com',
        password: 'gizli-sifre-123',
      ),
    );
    await _openFriends(
      tester,
      user: null,
      backend: backend,
      overrides: [
        textSharerProvider.overrideWithValue((text) async => shared.add(text)),
      ],
    );
    expect(_key('friends-empty'), findsOneWidget);
    await tapVisible(tester, _key('share-my-code'));
    expect(
      shared.single,
      contains(FriendCode.display(FriendCode.forUser('new-user-1'))),
    );
  });

  testWidgets('error state with retry', (tester) async {
    await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      overrides: [
        friendsOverviewProvider.overrideWith(
          (ref) => Stream.error(StateError('offline')),
        ),
      ],
    );
    await tapVisible(tester, find.text(HomeStrings.navFriends));
    expect(find.text(FriendsStrings.loadError), findsOneWidget);
    expect(find.text(CoreStrings.retry), findsOneWidget);
  });

  testWidgets('Supabase mode: "Yakında", no badge, no messages', (
    tester,
  ) async {
    await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      overrides: [
        capabilitiesProvider.overrideWithValue(Capabilities.supabase7b),
      ],
    );
    expect(_key('tab-badge-${HomeStrings.navFriends}'), findsNothing);
    expect(_key('tab-badge-${HomeStrings.navMessages}'), findsNothing);
    await tapVisible(tester, find.text(HomeStrings.navFriends));
    expect(find.text(CoreStrings.comingSoon), findsOneWidget);
    expect(_key('friends-add'), findsNothing);
    for (final route in [AppRoutes.messages, AppRoutes.blockedUsers]) {
      await pushRoute(tester, route);
      expect(find.text(MessagesStrings.empty), findsNothing);
      expect(find.text(CoreStrings.comingSoon), findsOneWidget);
    }
  });
}
