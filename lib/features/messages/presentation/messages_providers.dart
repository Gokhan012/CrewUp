import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../friends/presentation/friends_providers.dart';
import '../data/fake_message_repository.dart';
import '../data/message_repository.dart';
import '../domain/message.dart';

/// The messages backend: the fake only (hidden in Supabase mode with
/// `Capabilities.friends`). One instance for the whole app run, whoever
/// is signed in, so switching users shows the other side of a chat.
final messageRepositoryProvider = Provider<MessageRepository>((ref) {
  final repository = FakeMessageRepository(
    social: ref.watch(fakeSocialStoreProvider),
    users: ref.watch(fakeUserStoreProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final conversationsProvider =
    StreamProvider.autoDispose<List<ConversationPreview>>((ref) {
      final user = ref.watch(currentUserProvider);
      if (user == null) return Stream.value(const []);
      return ref.watch(messageRepositoryProvider).watchConversations(user.id);
    });

final chatMessagesProvider = StreamProvider.autoDispose
    .family<List<Message>, String>((ref, conversationId) {
      final user = ref.watch(currentUserProvider);
      if (user == null) return Stream.value(const []);
      return ref
          .watch(messageRepositoryProvider)
          .watchMessages(conversationId, userId: user.id);
    });

final unreadMessagesProvider = StreamProvider.autoDispose<int>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return Stream.value(0);
  return ref.watch(messageRepositoryProvider).watchUnreadCount(user.id);
});
