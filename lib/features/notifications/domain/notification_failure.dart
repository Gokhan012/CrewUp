import '../../../core/domain_failure.dart';

/// Errors a `NotificationRepository` can throw.
sealed class NotificationFailure implements DomainFailure {
  const NotificationFailure();
}

final class NotificationNotFound extends NotificationFailure {
  const NotificationNotFound();
}

/// Only the recipient marks or deletes a notification.
final class NotificationRecipientOnly extends NotificationFailure {
  const NotificationRecipientOnly();
}

final class UnknownNotificationFailure extends NotificationFailure {
  const UnknownNotificationFailure([this.cause]);

  /// Original error, for debugging only; never shown to the user.
  final Object? cause;
}
