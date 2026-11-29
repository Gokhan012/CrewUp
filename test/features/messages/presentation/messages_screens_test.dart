import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/messages/domain/message.dart';
import 'package:etkinlik_organizatoru/features/messages/presentation/chat_screen.dart';
import 'package:etkinlik_organizatoru/features/messages/presentation/messages_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

final _mertChat = Conversation.idFor('user-1', 'user-2');

Future<TestBackend> _openMessages(
  WidgetTester tester, {
  String user = 'ece@ornek.com',
}) async {
  final backend = await pumpTestApp(tester, signedInAs: user);
  await tapVisible(tester, find.text(HomeStrings.navMessages));
  return backend;
}

IconButton _sendButton(WidgetTester tester) => tester.widget<IconButton>(
  find.widgetWithIcon(IconButton, Icons.send_rounded),
);

void main() {
  testWidgets('list: newest first, unread badge, preview', (tester) async {
    await _openMessages(tester);
    final mert = find.byKey(ValueKey('conversation-$_mertChat'));
    expect(mert, findsOneWidget);
    expect(find.descendant(of: mert, matching: find.text('1')), findsOneWidget);
    expect(
      find.descendant(of: mert, matching: find.text('Saat kaçta buluşuyoruz?')),
      findsOneWidget,
    );
    // My own last message to Selin has the "Sen: " prefix.
    expect(
      find.text('${MessagesStrings.you}Gördüm, pastayı ben alıyorum.'),
      findsOneWidget,
    );
  });

  testWidgets('opening a chat marks it read; send a message and see it', (
    tester,
  ) async {
    final backend = await _openMessages(tester);
    await tapVisible(tester, find.byKey(ValueKey('conversation-$_mertChat')));
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(find.text('Saat kaçta buluşuyoruz?'), findsOneWidget);
    expect(find.text(MessagesStrings.today), findsOneWidget);
    // Repository futures run outside the fake clock.
    expect(
      await tester.runAsync(
        () => backend.messages.watchUnreadCount('user-1').first,
      ),
      0,
    );

    // Empty: send disabled.
    expect(_sendButton(tester).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('chat-input')), '   ');
    await tester.pump();
    expect(_sendButton(tester).onPressed, isNull);

    await tester.enterText(
      find.byKey(const ValueKey('chat-input')),
      ' 11:00 olsun ',
    );
    await tester.pump();
    await tester.tap(find.byTooltip(MessagesStrings.send));
    await tester.pumpAndSettle();
    expect(find.text('11:00 olsun'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('chat-input')))
          .controller!
          .text,
      isEmpty,
    );
    final stored = await tester.runAsync(
      () => backend.messages.watchMessages(_mertChat, userId: 'user-2').first,
    );
    expect(stored!.last.text, '11:00 olsun');
  });

  testWidgets('counter near the limit; too long cannot be sent', (
    tester,
  ) async {
    await _openMessages(tester);
    await tapVisible(tester, find.byKey(ValueKey('conversation-$_mertChat')));
    expect(find.byKey(const ValueKey('chat-counter')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('chat-input')), 'a' * 950);
    await tester.pump();
    expect(find.text('950/1000'), findsOneWidget);
    expect(_sendButton(tester).onPressed, isNotNull);
    await tester.enterText(
      find.byKey(const ValueKey('chat-input')),
      'a' * 1001,
    );
    await tester.pump();
    expect(_sendButton(tester).onPressed, isNull);
  });

  testWidgets('new message: pick a friend, conversation is created', (
    tester,
  ) async {
    final backend = await _openMessages(tester);
    await tester.runAsync(
      () => backend.friends.acceptRequest('user-4', userId: 'user-1'),
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byTooltip(MessagesStrings.newMessage));
    await tapVisible(tester, find.byKey(const ValueKey('pick-user-4')));
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(find.text(MessagesStrings.noMessagesYet), findsOneWidget);
  });

  testWidgets('empty list leads to the friends tab', (tester) async {
    // Berk has no conversations.
    await _openMessages(tester, user: 'berk@ornek.com');
    expect(find.text(MessagesStrings.empty), findsOneWidget);
    await tapVisible(tester, find.text(MessagesStrings.toFriends));
    // Back on the friends tab, on "Arkadaşlarım".
    expect(find.byKey(const ValueKey('friends-section-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('friends-search')), findsOneWidget);
  });

  testWidgets('search by name and the "Okunmamış" filter', (tester) async {
    await _openMessages(tester);
    final mert = find.byKey(ValueKey('conversation-$_mertChat'));
    final selin = find.byKey(
      ValueKey('conversation-${Conversation.idFor('user-1', 'user-3')}'),
    );
    await tester.enterText(
      find.byKey(const ValueKey('conversations-search')),
      'sel',
    );
    await tester.pumpAndSettle();
    expect(mert, findsNothing);
    expect(selin, findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('conversations-search')),
      '',
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey('conversations-unread')),
    );
    expect(mert, findsOneWidget);
    expect(selin, findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('conversations-search')),
      'sel',
    );
    await tester.pumpAndSettle();
    expect(find.text(MessagesStrings.noMatch), findsOneWidget);
  });

  testWidgets('blocked: the composer is replaced by a notice', (tester) async {
    final backend = await _openMessages(tester);
    backend.social.update((g) => g.block('user-2', 'user-1', TestBackend.now));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(ValueKey('conversation-$_mertChat')));
    expect(find.byKey(const ValueKey('chat-cannot-send')), findsOneWidget);
    expect(find.byKey(const ValueKey('chat-input')), findsNothing);
  });
}
