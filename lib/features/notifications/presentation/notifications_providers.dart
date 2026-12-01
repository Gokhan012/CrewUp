import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/app_config.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/fake_notification_repository.dart';
import '../data/fake_notification_store.dart';
import '../data/notification_repository.dart';
import '../data/supabase_notification_repository.dart';
import '../domain/app_notification.dart';

final fakeNotificationStoreProvider = Provider<FakeNotificationStore>((ref) {
  final store = FakeNotificationStore(seedAt: DateTime.now());
  ref.onDispose(store.dispose);
  return store;
});

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => ref.watch(appConfigProvider).isSupabase
      ? SupabaseNotificationRepository(Supabase.instance.client)
      : FakeNotificationRepository(
          store: ref.watch(fakeNotificationStoreProvider),
        ),
);

final myNotificationsProvider =
    StreamProvider.autoDispose<List<AppNotification>>((ref) {
      final userId = ref.watch(currentUserProvider.select((u) => u?.id));
      if (userId == null) return Stream.value(const []);
      return ref
          .watch(notificationRepositoryProvider)
          .watchMyNotifications(userId);
    });

final unreadNotificationCountProvider = StreamProvider.autoDispose<int>((ref) {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return Stream.value(0);
  return ref.watch(notificationRepositoryProvider).watchUnreadCount(userId);
});
