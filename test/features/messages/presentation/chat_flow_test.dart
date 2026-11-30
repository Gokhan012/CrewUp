import 'package:etkinlik_organizatoru/app/router.dart';
import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/messages/domain/message.dart';
import 'package:etkinlik_organizatoru/features/messages/presentation/chat_screen.dart';
import 'package:etkinlik_organizatoru/features/messages/presentation/messages_strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

const _ece = 'user-1';
const _mert = 'user-2';
final _chat = Conversation.idFor(_ece, _mert);

Finder _row(String id) => find.byKey(ValueKey('conversation-$id'));
final _tabBadge = find.byKey(
  const ValueKey('tab-badge-${HomeStrings.navMessages}'),
);

Future<List<Message>> _messages(WidgetTester t, TestBackend b) async => (await t
    .runAsync(() => b.messages.watchMessages(_chat, userId: _ece).first))!;

Future<void> _switchTo(WidgetTester t, TestBackend b, String email) async {
  await t.runAsync(
    () => b.auth.signIn(email: email, password: fakeSeedPassword),
  );
  await t.pumpAndSettle();
}

Future<void> _openMessagesTab(WidgetTester t) async {
  _router(t).go(AppRoutes.messages);
  await t.pumpAndSettle();
}

GoRouter _router(WidgetTester t) =>
    ProviderScope.containerOf(t.element(find.byType(Navigator).first))
        .read(routerProvider);

Future<void> _type(WidgetTester t, String text) async {
  await t.enterText(find.byKey(const ValueKey('chat-input')), text);
  await t.pump();
}

double _offset(WidgetTester t) => t
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(const ValueKey('chat-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position
    .pixels;

void main() {
  testWidgets('a send creates one message; nothing answers later', (
    tester,
  ) async {
    final backend = await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    final before = (await _messages(tester, backend)).length;
    await pushRoute(tester, AppRoutes.chat(_chat));
    await _type(tester, 'Selam Mert');
    await tester.tap(find.byTooltip(MessagesStrings.send));
    await tester.pumpAndSettle();

    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    final after = await _messages(tester, backend);
    expect(after.length, before + 1);
    expect(after.last.senderId, _ece);
    expect(after.last.text, 'Selam Mert');
  });

  testWidgets('Ece → Mert → Ece: unread, badges, read, "Görüldü"', (
    tester,
  ) async {
    final backend = await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await pushRoute(tester, AppRoutes.chat(_chat));
    await _type(tester, 'Pikniğe geliyor musun?');
    await tester.tap(find.byTooltip(MessagesStrings.send));
    await tester.pumpAndSettle();
    expect(find.text(MessagesStrings.sent), findsOneWidget);
    _router(tester).pop();
    await tester.pumpAndSettle();

    await _openMessagesTab(tester);
    expect(_tabBadge, findsNothing);
    expect(
      find.descendant(
        of: _row(_chat),
        matching: find.text('${MessagesStrings.you}Pikniğe geliyor musun?'),
      ),
      findsOneWidget,
    );

    await _switchTo(tester, backend, 'mert@ornek.com');
    await _openMessagesTab(tester);
    expect(_tabBadge, findsOneWidget);
    expect(
      find.descendant(of: _tabBadge, matching: find.text('1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _row(_chat), matching: find.text('1')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _row(_chat),
        matching: find.text('Pikniğe geliyor musun?'),
      ),
      findsOneWidget,
    );

    await tapVisible(tester, _row(_chat));
    expect(find.text('Pikniğe geliyor musun?'), findsOneWidget);
    await _type(tester, 'Evet, geliyorum!');
    await tester.tap(find.byTooltip(MessagesStrings.send));
    await tester.pumpAndSettle();
    _router(tester).pop();
    await tester.pumpAndSettle();
    expect(_tabBadge, findsNothing);
    expect(
      await tester.runAsync(
        () => backend.messages.watchUnreadCount(_mert).first,
      ),
      0,
    );

    await _switchTo(tester, backend, 'ece@ornek.com');
    await _openMessagesTab(tester);
    expect(
      find.descendant(of: _tabBadge, matching: find.text('1')),
      findsOneWidget,
    );
    await tapVisible(tester, _row(_chat));
    expect(find.text('Evet, geliyorum!'), findsOneWidget);
    expect(find.text(MessagesStrings.seen), findsOneWidget);
    expect(find.text(MessagesStrings.sent), findsNothing);
  });

  testWidgets('every entry point opens the same conversation', (tester) async {
    final backend = await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    final ids = <String>{};
    Future<void> expectChat() async {
      expect(find.byType(ChatScreen), findsOneWidget);
      ids.add(
        tester.widget<ChatScreen>(find.byType(ChatScreen)).conversationId,
      );
      _router(tester).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ChatScreen), findsNothing);
    }

    await _openMessagesTab(tester);
    await tapVisible(tester, _row(_chat));
    await expectChat();
    await tapVisible(tester, find.byTooltip(MessagesStrings.newMessage));
    await tapVisible(tester, find.byKey(const ValueKey('pick-user-2')));
    await expectChat();
    _router(tester).push(AppRoutes.friend(_mert));
    await tester.pumpAndSettle();
    final detail = find.byKey(const ValueKey('detail-message'));
    await tester.ensureVisible(detail);
    await tester.tap(detail);
    await tester.tap(detail, warnIfMissed: false);
    await tester.pumpAndSettle();
    await expectChat();

    expect(ids, {_chat});
    final list = await tester.runAsync(
      () => backend.messages.watchConversations(_ece).first,
    );
    expect(list!.where((c) => c.other.id == _mert), hasLength(1));
  });

  testWidgets('double tap on send sends once; empty and too long never', (
    tester,
  ) async {
    final backend = await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    final before = (await _messages(tester, backend)).length;
    await pushRoute(tester, AppRoutes.chat(_chat));

    await _type(tester, 'Bir kez');
    await tester.tap(find.byTooltip(MessagesStrings.send));
    await tester.tap(find.byTooltip(MessagesStrings.send), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect((await _messages(tester, backend)).length, before + 1);

    for (final text in ['    ', 'x' * 1001]) {
      await _type(tester, text);
      await tester.tap(
        find.byTooltip(MessagesStrings.send),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
    }
    expect((await _messages(tester, backend)).length, before + 1);
  });

  testWidgets('blocked: no composer on either side', (tester) async {
    final backend = await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    backend.social.update((g) => g.block(_mert, _ece, TestBackend.now));
    await pushRoute(tester, AppRoutes.chat(_chat));
    expect(find.byKey(const ValueKey('chat-cannot-send')), findsOneWidget);
    expect(find.byKey(const ValueKey('chat-input')), findsNothing);
    _router(tester).pop();
    await tester.pumpAndSettle();

    await _switchTo(tester, backend, 'mert@ornek.com');
    await pushRoute(tester, AppRoutes.chat(_chat));
    expect(find.byKey(const ValueKey('chat-cannot-send')), findsOneWidget);
    expect(find.byKey(const ValueKey('chat-input')), findsNothing);
  });

  testWidgets('scroll: opens at the newest; incoming messages leave me where '
      'I read; my send goes back to the newest', (tester) async {
    final backend = await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await tester.runAsync(() async {
      for (var i = 1; i <= 30; i++) {
        await backend.messages.send(_chat, 'Mesaj $i', userId: _ece);
      }
    });
    await pushRoute(tester, AppRoutes.chat(_chat));
    expect(find.text('Mesaj 30'), findsOneWidget);
    expect(_offset(tester), 0);

    await tester.drag(
      find.byKey(const ValueKey('chat-list')),
      const Offset(0, 600),
    );
    await tester.pumpAndSettle();
    final reading = _offset(tester);
    expect(reading, greaterThan(0));

    await tester.runAsync(
      () => backend.messages.send(_chat, 'Yeni gelen', userId: _mert),
    );
    await tester.pumpAndSettle();
    expect(_offset(tester), reading);

    await _type(tester, 'Benim cevabım');
    await tester.tap(find.byTooltip(MessagesStrings.send));
    await tester.pumpAndSettle();
    expect(_offset(tester), 0);
    expect(find.text('Benim cevabım'), findsOneWidget);
  });

  testWidgets('leaving the chat while sending causes no error', (tester) async {
    final backend = await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    final before = (await _messages(tester, backend)).length;
    await pushRoute(tester, AppRoutes.chat(_chat));
    await _type(tester, 'Giderken');
    await tester.tap(find.byTooltip(MessagesStrings.send));
    _router(tester).pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(ChatScreen), findsNothing);
    expect((await _messages(tester, backend)).length, before + 1);
  });

  testWidgets('a very long word wraps inside the bubble', (tester) async {
    final backend = await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      size: const Size(320, 568),
    );
    await tester.runAsync(
      () => backend.messages.send(_chat, 'a' * 400, userId: _ece),
    );
    await pushRoute(tester, AppRoutes.chat(_chat));
    expect(tester.takeException(), isNull);
    expect(find.text('a' * 400), findsOneWidget);
  });
}
