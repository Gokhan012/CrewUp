import '../../friends/domain/friendship.dart';
import '../domain/message.dart';

abstract final class MessageRows {
  static DateTime? _time(Object? value) =>
      value == null ? null : DateTime.parse(value as String).toLocal();

  static Message message(Map<String, dynamic> row) => Message(
    id: row['id'] as String,
    conversationId: row['conversation_id'] as String,
    senderId: row['sender_id'] as String,
    text: row['body'] as String,
    sentAt: _time(row['sent_at'])!,
    readAt: _time(row['read_at']),
  );

  static List<ConversationPreview> previews(
    Object? json,
    PublicProfile Function(Map<String, dynamic> row) profile,
  ) => [
    for (final row
        in (json as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>())
      if ((row['other'], row['last_message']) case (
        final Map<String, dynamic> other,
        final Map<String, dynamic> last,
      ))
        ConversationPreview(
          conversationId: row['conversation_id'] as String,
          other: profile(other),
          lastMessage: message(last),
          unread: (row['unread'] as num?)?.toInt() ?? 0,
        ),
  ];
}
