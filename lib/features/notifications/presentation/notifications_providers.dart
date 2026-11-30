import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/fake_notification_repository.dart';
import '../data/fake_notification_store.dart';
import '../data/notification_repository.dart';
import '../domain/app_notification.dart';

/// Notifications table shared by the fakes. Gone in the Supabase step.
final fakeNotificationStoreProvider = Provider<FakeNotificationStore>((ref) {
  final store = FakeNotificationStore(seedAt: DateTime.now());
  ref.onDispose(store.dispose);
  return store;
});

/// The notification backend. The Supabase step replaces the fake here.
final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => FakeNotificationRepository(
    store: ref.watch(fakeNotificationStoreProvider),
  ),
);

/// My notifications, newest first; follows user switches.
final myNotificationsProvider =
    StreamProvider.autoDispose<List<AppNotification>>((ref) {
      final userId = ref.watch(currentUserProvider.select((u) => u?.id));
      if (userId == null) return Stream.value(const []);
      return ref
          .watch(notificationRepositoryProvider)
          .watchMyNotifications(userId);
    });

/// Unread count for the bell; follows user switches.
final unreadNotificationCountProvider = StreamProvider.autoDispose<int>((ref) {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return Stream.value(0);
  return ref.watch(notificationRepositoryProvider).watchUnreadCount(userId);
});
