import '../../../core/domain_failure.dart';

sealed class NotificationFailure implements DomainFailure {
  const NotificationFailure();
}

final class NotificationNotFound extends NotificationFailure {
  const NotificationNotFound();
}

final class NotificationRecipientOnly extends NotificationFailure {
  const NotificationRecipientOnly();
}

final class NotificationNetworkFailure extends NotificationFailure {
  const NotificationNetworkFailure();
}

final class UnknownNotificationFailure extends NotificationFailure {
  const UnknownNotificationFailure([this.cause]);

  final Object? cause;
}
