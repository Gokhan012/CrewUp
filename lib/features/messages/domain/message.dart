import '../../../core/domain_failure.dart';
import '../../friends/domain/friendship.dart';

/// A direct message. Maps to a future `messages` table (step 7e).
class Message {
  const Message({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.text,
    required this.sentAt,
    this.readAt,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String text;
  final DateTime sentAt;

  /// When the recipient saw it; null while unread.
  final DateTime? readAt;

  bool isUnreadFor(String userId) => senderId != userId && readAt == null;

  Message read(DateTime at) => Message(
    id: id,
    conversationId: conversationId,
    senderId: senderId,
    text: text,
    sentAt: sentAt,
    readAt: at,
  );
}

/// Between exactly two different users; one per pair.
class Conversation {
  Conversation(String a, String b)
    : assert(a != b),
      userA = a.compareTo(b) < 0 ? a : b,
      userB = a.compareTo(b) < 0 ? b : a;

  final String userA;
  final String userB;

  /// Stable id of the pair, whoever started it.
  String get id => idFor(userA, userB);

  static String idFor(String a, String b) =>
      a.compareTo(b) < 0 ? 'conv-$a-$b' : 'conv-$b-$a';

  bool involves(String userId) => userA == userId || userB == userId;

  String otherThan(String userId) => userA == userId ? userB : userA;
}

/// A row of the conversation list.
class ConversationPreview {
  const ConversationPreview({
    required this.conversationId,
    required this.other,
    required this.lastMessage,
    required this.unread,
  });

  final String conversationId;
  final PublicProfile other;

  /// Null for a conversation without messages yet.
  final Message? lastMessage;
  final int unread;
}

/// Errors of message actions.
sealed class MessageFailure implements DomainFailure {
  const MessageFailure();
}

/// Only friends message each other, and not if either blocked the other.
final class CannotMessage extends MessageFailure {
  const CannotMessage();
}

final class ConversationNotFound extends MessageFailure {
  const ConversationNotFound();
}

final class InvalidMessage extends MessageFailure {
  const InvalidMessage(this.error);

  final MessageTextError error;
}

final class UnknownMessageFailure extends MessageFailure {
  const UnknownMessageFailure([this.cause]);

  final Object? cause;
}

enum MessageTextError { empty, tooLong }

abstract final class MessageRules {
  static const maxLength = 1000;

  /// Shown from this many characters on.
  static const counterFrom = 900;

  /// Trimmed text; 1-[maxLength] characters (code points).
  static MessageTextError? validate(String text) {
    final length = text.trim().runes.length;
    if (length == 0) return MessageTextError.empty;
    if (length > maxLength) return MessageTextError.tooLong;
    return null;
  }
}

/// Chat rows in display order: a day separator before the first message
/// of each local day.
sealed class ChatItem {
  const ChatItem();
}

final class DaySeparator extends ChatItem {
  const DaySeparator(this.day);

  /// Midnight of the local day.
  final DateTime day;
}

final class MessageItem extends ChatItem {
  const MessageItem(this.message);

  final Message message;
}

/// [messages] oldest first. Stable: messages with the same time keep
/// their given (sending) order.
List<Message> oldestFirst(Iterable<Message> messages) {
  final indexed = messages.indexed.toList()
    ..sort((a, b) {
      final byTime = a.$2.sentAt.compareTo(b.$2.sentAt);
      return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
    });
  return [for (final (_, m) in indexed) m];
}

/// "Gönderildi" / "Görüldü" under my last message.
enum DeliveryState { sent, seen }

/// [me]'s last message in [messages] (oldest first) and whether the other
/// person has read it; null when I haven't written anything.
({String messageId, DeliveryState state})? myLastDelivery(
  List<Message> messages,
  String me,
) {
  for (final m in messages.reversed) {
    if (m.senderId != me) continue;
    return (
      messageId: m.id,
      state: m.readAt == null ? DeliveryState.sent : DeliveryState.seen,
    );
  }
  return null;
}

/// [messages] in sending order (oldest first, see [oldestFirst]), with
/// day separators.
List<ChatItem> chatItems(List<Message> messages) {
  final sorted = oldestFirst(messages);
  final items = <ChatItem>[];
  DateTime? lastDay;
  for (final m in sorted) {
    final day = DateTime(m.sentAt.year, m.sentAt.month, m.sentAt.day);
    if (day != lastDay) {
      items.add(DaySeparator(day));
      lastDay = day;
    }
    items.add(MessageItem(m));
  }
  return items;
}
