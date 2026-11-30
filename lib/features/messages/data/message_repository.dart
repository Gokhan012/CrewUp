import '../domain/message.dart';

abstract interface class MessageRepository {
  Stream<List<ConversationPreview>> watchConversations(String userId);

  Stream<List<Message>> watchMessages(
    String conversationId, {
    required String userId,
  });

  Stream<int> watchUnreadCount(String userId);

  Future<String> openConversation(String otherId, {required String userId});

  Future<Message> send(
    String conversationId,
    String text, {
    required String userId,
  });

  Future<void> markRead(String conversationId, {required String userId});
}
