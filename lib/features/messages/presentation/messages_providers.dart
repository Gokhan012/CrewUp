import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/app_config.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../friends/presentation/friends_providers.dart';
import '../data/fake_message_repository.dart';
import '../data/message_repository.dart';
import '../data/supabase_message_repository.dart';
import '../domain/message.dart';

final messageRepositoryProvider = Provider<MessageRepository>((ref) {
  if (ref.watch(appConfigProvider).isSupabase) {
    return SupabaseMessageRepository(Supabase.instance.client);
  }
  final repository = FakeMessageRepository(
    social: ref.watch(fakeSocialStoreProvider),
    users: ref.watch(fakeUserStoreProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final conversationsProvider =
    StreamProvider.autoDispose<List<ConversationPreview>>((ref) {
      final userId = ref.watch(currentUserProvider.select((u) => u?.id));
      if (userId == null) return Stream.value(const []);
      return ref.watch(messageRepositoryProvider).watchConversations(userId);
    });

final chatMessagesProvider = StreamProvider.autoDispose
    .family<List<Message>, String>((ref, conversationId) {
      final userId = ref.watch(currentUserProvider.select((u) => u?.id));
      if (userId == null) return Stream.value(const []);
      return ref
          .watch(messageRepositoryProvider)
          .watchMessages(conversationId, userId: userId);
    });

final unreadMessagesProvider = StreamProvider.autoDispose<int>((ref) {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return Stream.value(0);
  return ref.watch(messageRepositoryProvider).watchUnreadCount(userId);
});
