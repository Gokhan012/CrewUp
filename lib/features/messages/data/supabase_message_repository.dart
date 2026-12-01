import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/supabase_realtime.dart';
import '../../auth/data/avatar_files.dart';
import '../../friends/data/friend_rows.dart';
import '../domain/message.dart';
import 'message_repository.dart';
import 'message_rows.dart';
import 'supabase_message_errors.dart';

class SupabaseMessageRepository implements MessageRepository {
  SupabaseMessageRepository(this._client);

  final SupabaseClient _client;

  static const _historyLimit = 500;

  late final _people = FriendRows(
    (path) => AvatarFiles.publicUrl(_client, path),
  );

  Future<T> _guard<T>(String operation, Future<T> Function() action) async {
    try {
      return await action();
    } catch (error, stack) {
      AppLogger.error('MESSAGES', operation, error, stack);
      throw mapMessageError(error);
    }
  }

  Stream<T> _watch<T>(
    String name,
    Map<String, String> filters,
    Future<T> Function() fetch,
  ) => realtimeQuery(
    client: _client,
    name: name,
    fetch: () => _guard('messages.watch', fetch),
    listen: (channel, refresh) {
      for (final MapEntry(key: column, :value) in filters.entries) {
        channel.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: column,
            value: value,
          ),
          callback: (_) => refresh(),
        );
      }
      return channel;
    },
  );

  @override
  Stream<List<ConversationPreview>> watchConversations(String userId) => _watch(
    'conversations',
    {'recipient_id': userId, 'sender_id': userId},
    () async => MessageRows.previews(
      await _client.rpc('my_conversations'),
      _people.profile,
    ),
  );

  @override
  Stream<List<Message>> watchMessages(
    String conversationId, {
    required String userId,
  }) => _watch(
    'messages-$conversationId',
    {'conversation_id': conversationId},
    () async {
      final conversation = await _client
          .from('conversations')
          .select('id')
          .eq('id', conversationId)
          .maybeSingle();
      if (conversation == null) throw const ConversationNotFound();
      final rows = await _client
          .from('messages')
          .select()
          .eq('conversation_id', conversationId)
          .order('seq', ascending: false)
          .limit(_historyLimit);
      return [for (final row in rows.reversed) MessageRows.message(row)];
    },
  );

  @override
  Stream<int> watchUnreadCount(String userId) => _watch(
    'messages-unread',
    {'recipient_id': userId},
    () => _client
        .from('messages')
        .count()
        .eq('recipient_id', userId)
        .isFilter('read_at', null),
  );

  @override
  Future<String> openConversation(String otherId, {required String userId}) =>
      _guard('messages.open', () async {
        return await _client.rpc(
          'open_conversation',
          params: {'p_other': otherId},
        ) as String;
      });

  @override
  Future<Message> send(
    String conversationId,
    String text, {
    required String userId,
  }) => _guard('messages.send', () async {
    final error = MessageRules.validate(text);
    if (error != null) throw InvalidMessage(error);
    final row = await _client.rpc(
      'send_message',
      params: {'p_conversation_id': conversationId, 'p_body': text.trim()},
    );
    return MessageRows.message(row as Map<String, dynamic>);
  });

  @override
  Future<void> markRead(String conversationId, {required String userId}) =>
      _guard('messages.markRead', () async {
        await _client.rpc(
          'mark_conversation_read',
          params: {'p_conversation_id': conversationId},
        );
      });
}
