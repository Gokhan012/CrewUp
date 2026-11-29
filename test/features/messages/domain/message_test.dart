import 'package:etkinlik_organizatoru/features/messages/domain/message.dart';
import 'package:flutter_test/flutter_test.dart';

Message _m(String id, DateTime at, {String from = 'a', DateTime? readAt}) =>
    Message(
      id: id,
      conversationId: 'c',
      senderId: from,
      text: id,
      sentAt: at,
      readAt: readAt,
    );

void main() {
  test('text rules: trimmed, 1-1000 characters', () {
    expect(MessageRules.validate(''), MessageTextError.empty);
    expect(MessageRules.validate('   \n '), MessageTextError.empty);
    expect(MessageRules.validate(' merhaba '), isNull);
    expect(MessageRules.validate('ş' * 1000), isNull);
    expect(MessageRules.validate('ş' * 1001), MessageTextError.tooLong);
    // Surrounding spaces don't count.
    expect(MessageRules.validate('  ${'a' * 1000}  '), isNull);
  });

  test('one conversation id per pair, whoever starts', () {
    expect(
      Conversation('user-2', 'user-1').id,
      Conversation('user-1', 'user-2').id,
    );
    expect(Conversation.idFor('b', 'a'), 'conv-a-b');
    final c = Conversation('b', 'a');
    expect(c.otherThan('a'), 'b');
    expect(c.involves('c'), isFalse);
  });

  test('unread only for the recipient', () {
    final m = _m('1', DateTime(2026), from: 'a');
    expect(m.isUnreadFor('b'), isTrue);
    expect(m.isUnreadFor('a'), isFalse);
    expect(m.read(DateTime(2026, 2)).isUnreadFor('b'), isFalse);
  });

  test('chat items: oldest first with a separator per day', () {
    final items = chatItems([
      _m('3', DateTime(2026, 11, 23, 9)),
      _m('1', DateTime(2026, 11, 22, 20)),
      _m('2', DateTime(2026, 11, 22, 21)),
    ]);
    expect(items, hasLength(5));
    expect((items[0] as DaySeparator).day, DateTime(2026, 11, 22));
    expect((items[1] as MessageItem).message.id, '1');
    expect((items[2] as MessageItem).message.id, '2');
    expect((items[3] as DaySeparator).day, DateTime(2026, 11, 23));
    expect((items[4] as MessageItem).message.id, '3');
    expect(chatItems(const []), isEmpty);
  });

  test('same time: sending order is kept (stable)', () {
    final t = DateTime(2026, 11, 23, 10);
    // Many equal times, so an unstable sort would shuffle them.
    final sent = [for (var i = 0; i < 40; i++) _m('m$i', t)];
    final earlier = _m('first', t.subtract(const Duration(minutes: 1)));
    expect(
      [
        for (final m in oldestFirst([...sent, earlier])) m.id,
      ],
      ['first', for (var i = 0; i < 40; i++) 'm$i'],
    );
    final items = chatItems(sent).whereType<MessageItem>();
    expect(
      [for (final i in items) i.message.id],
      [for (var i = 0; i < 40; i++) 'm$i'],
    );
  });

  test('"Gönderildi" / "Görüldü" for my last message', () {
    final t = DateTime(2026, 11, 23, 10);
    expect(myLastDelivery([_m('1', t, from: 'b')], 'a'), isNull);
    final unseen = [
      _m('1', t, from: 'a', readAt: t),
      _m('2', t, from: 'a'),
      _m('3', t, from: 'b'),
    ];
    expect(myLastDelivery(unseen, 'a'), (
      messageId: '2',
      state: DeliveryState.sent,
    ));
    final seen = [_m('1', t, from: 'a', readAt: t)];
    expect(myLastDelivery(seen, 'a')!.state, DeliveryState.seen);
  });
}
