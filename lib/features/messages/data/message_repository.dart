import '../domain/message.dart';

/// Direct messages between friends. Every method throws a `MessageFailure`
/// on error; `userId` is the acting, signed-in user. Fake mode only for
/// now (step 7e adds the backend).
abstract interface class MessageRepository {
  /// My conversations, newest activity first; updates live.
  Stream<List<ConversationPreview>> watchConversations(String userId);

  /// Messages of one of my conversations, oldest first; updates live.
  Stream<List<Message>> watchMessages(
    String conversationId, {
    required String userId,
  });

  /// Unread messages to me, over all conversations.
  Stream<int> watchUnreadCount(String userId);

  /// The conversation with [otherId], created if there is none yet.
  /// Friends only, not when either blocked the other.
  Future<String> openConversation(String otherId, {required String userId});

  /// Sends trimmed [text] (1-1000 characters).
  Future<Message> send(
    String conversationId,
    String text, {
    required String userId,
  });

  /// Marks the messages to me in the conversation as read.
  Future<void> markRead(String conversationId, {required String userId});
}
