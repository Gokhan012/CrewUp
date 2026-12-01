import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_network.dart';
import '../domain/message.dart';

MessageFailure mapMessageError(Object error) {
  if (error is MessageFailure) return error;
  if (error is PostgrestException) {
    switch (error.message.trim()) {
      case 'CONVERSATION_NOT_FOUND':
        return const ConversationNotFound();
      case 'CANNOT_MESSAGE':
        return const CannotMessage();
      case 'MESSAGE_EMPTY':
        return const InvalidMessage(MessageTextError.empty);
      case 'MESSAGE_TOO_LONG':
        return const InvalidMessage(MessageTextError.tooLong);
      case 'NOT_AUTHENTICATED':
        return UnknownMessageFailure(error);
    }
  }
  if (isSupabaseNetworkError(error)) return const MessageNetworkFailure();
  return UnknownMessageFailure(error);
}
