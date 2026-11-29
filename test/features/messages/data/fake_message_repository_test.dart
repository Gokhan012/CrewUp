import 'package:etkinlik_organizatoru/features/auth/data/fake_user_store.dart';
import 'package:etkinlik_organizatoru/features/friends/data/fake_social_store.dart';
import 'package:etkinlik_organizatoru/features/messages/data/fake_message_repository.dart';
import 'package:etkinlik_organizatoru/features/messages/domain/message.dart';
import 'package:flutter_test/flutter_test.dart';

const ece = 'user-1';
const mert = 'user-2';
const selin = 'user-3';
const zeynep = 'user-5'; // not Ece's friend
const ayse = 'user-10';

void main() {
  final now = DateTime(2026, 11, 23, 10);
  late FakeSocialStore social;
  late FakeMessageRepository repo;

  setUp(() {
    social = FakeSocialStore(clock: () => now);
    repo = FakeMessageRepository(
      social: social,
      users: FakeUserStore(),
      delay: Duration.zero,
    );
  });

  tearDown(() {
    repo.dispose();
    social.dispose();
  });

  Future<List<Message>> messagesOf(String id, String userId) =>
      repo.watchMessages(id, userId: userId).first;

  test('seed is consistent on both sides', () async {
    final ece_ = await repo.watchConversations(ece).first;
    expect(ece_.map((c) => c.other.id), [mert, selin]);
    expect(ece_.first.unread, 1);
    expect(await repo.watchUnreadCount(ece).first, 1);

    // Mert sees the same conversation; its last message is his own.
    final mert_ = await repo.watchConversations(mert).first;
    expect(mert_.single.conversationId, ece_.first.conversationId);
    expect(mert_.single.unread, 0);
    expect(mert_.single.lastMessage!.senderId, mert);
    expect(await repo.watchUnreadCount(mert).first, 0);

    final selin_ = await repo.watchConversations(selin).first;
    expect(selin_.single.unread, 0);
    expect(
      await messagesOf(selin_.single.conversationId, selin),
      await messagesOf(selin_.single.conversationId, ece),
    );
  });

  test('a send creates exactly one message; nothing answers', () async {
    final id = await repo.openConversation(mert, userId: ece);
    final before = (await messagesOf(id, ece)).length;
    final sent = await repo.send(id, '  Saat 11 olsun  ', userId: ece);
    expect(sent.text, 'Saat 11 olsun');
    // Let any (wrongly) scheduled work run.
    await Future<void>.delayed(const Duration(seconds: 1));
    final after = await messagesOf(id, ece);
    expect(after.length, before + 1);
    expect(after.last.id, sent.id);
    expect(after.where((m) => m.senderId == mert).length, 2); // seed only
  });

  test(
    'read state is per user: unread for Mert only, then "Görüldü"',
    () async {
      final id = await repo.openConversation(mert, userId: ece);
      await repo.send(id, 'Selam Mert', userId: ece);

      // Ece's own message is never unread for her.
      expect(await repo.watchUnreadCount(ece).first, 1); // seeded one
      expect(await repo.watchUnreadCount(mert).first, 1);
      expect(
        myLastDelivery(await messagesOf(id, ece), ece)!.state,
        DeliveryState.sent,
      );

      // Mert opens the chat.
      await repo.markRead(id, userId: mert);
      expect(await repo.watchUnreadCount(mert).first, 0);
      // Ece's own unread (from Mert) is untouched by Mert reading.
      expect(await repo.watchUnreadCount(ece).first, 1);
      expect(
        myLastDelivery(await messagesOf(id, ece), ece)!.state,
        DeliveryState.seen,
      );

      // Mert answers: unread for Ece.
      await repo.send(id, 'Selam Ece', userId: mert);
      expect(await repo.watchUnreadCount(ece).first, 2);
      await repo.markRead(id, userId: ece);
      expect(await repo.watchUnreadCount(ece).first, 0);
    },
  );

  test('one conversation per pair from every side', () async {
    final a = await repo.openConversation(selin, userId: ece);
    final b = await repo.openConversation(ece, userId: selin);
    final c = await repo.openConversation(selin, userId: ece);
    expect({a, b, c}, {Conversation.idFor(ece, selin)});
    final list = await repo.watchConversations(ece).first;
    expect(list.where((p) => p.other.id == selin), hasLength(1));
    expect(list, hasLength(2));
  });

  test(
    'an opened, empty conversation is listed only after a message',
    () async {
      social.update(
        (g) => g.sendRequest(ece, zeynep, now).accept(zeynep, ece, now),
      );
      final id = await repo.openConversation(zeynep, userId: ece);
      expect(
        (await repo.watchConversations(zeynep).first).map(
          (c) => c.conversationId,
        ),
        isNot(contains(id)),
      );
      await repo.send(id, 'Merhaba', userId: ece);
      final list = await repo.watchConversations(zeynep).first;
      expect(list.single.conversationId, id);
      expect(list.single.unread, 1);
    },
  );

  test('list: newest last message first, stable for equal times', () async {
    final selinChat = await repo.openConversation(selin, userId: ece);
    final mertChat = await repo.openConversation(mert, userId: ece);
    // The same clock time for both: the later send wins.
    await repo.send(selinChat, 'Bir', userId: ece);
    await repo.send(mertChat, 'İki', userId: ece);
    expect((await repo.watchConversations(ece).first).map((c) => c.other.id), [
      mert,
      selin,
    ]);
    await repo.send(selinChat, 'Üç', userId: ece);
    expect((await repo.watchConversations(ece).first).map((c) => c.other.id), [
      selin,
      mert,
    ]);
    // In the chat, equal times keep the sending order.
    final texts = (await messagesOf(selinChat, ece)).map((m) => m.text);
    expect(texts.skip(texts.length - 2), ['Bir', 'Üç']);
  });

  test('rules: friends only, not blocked, 1-1000 characters', () async {
    await expectLater(
      repo.openConversation(zeynep, userId: ece),
      throwsA(isA<CannotMessage>()),
    );
    final id = await repo.openConversation(selin, userId: ece);
    for (final (text, error) in [
      ('   ', MessageTextError.empty),
      ('x' * 1001, MessageTextError.tooLong),
    ]) {
      await expectLater(
        repo.send(id, text, userId: ece),
        throwsA(isA<InvalidMessage>().having((e) => e.error, 'error', error)),
      );
    }
    expect(await repo.send(id, 'x' * 1000, userId: ece), isA<Message>());

    social.update((g) => g.block(selin, ece, now));
    // Blocked: neither side can send.
    for (final from in [ece, selin]) {
      await expectLater(
        repo.send(id, 'Merhaba', userId: from),
        throwsA(isA<CannotMessage>()),
      );
    }
    await expectLater(
      messagesOf(id, ayse),
      throwsA(isA<ConversationNotFound>()),
    );
  });
}
