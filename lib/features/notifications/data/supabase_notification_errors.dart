import '../../../core/supabase_network.dart';
import '../domain/notification_failure.dart';

NotificationFailure mapNotificationError(Object error) {
  if (error is NotificationFailure) return error;
  if (isSupabaseNetworkError(error)) return const NotificationNetworkFailure();
  return UnknownNotificationFailure(error);
}
