import '../../../core/formatters.dart';
import '../../../core/money.dart';
import '../domain/app_notification.dart';
import 'notification_strings.dart';

/// A piece of notification text; [bold] parts are names and titles.
class TextSegment {
  const TextSegment(this.text, {this.bold = false});

  final String text;
  final bool bold;

  @override
  bool operator ==(Object other) =>
      other is TextSegment && other.text == text && other.bold == bold;

  @override
  int get hashCode => Object.hash(text, bold);

  @override
  String toString() => bold ? '**$text**' : text;
}

/// "Etkinlik · Selin 3 fotoğraf ekledi." as segments, for the
/// [recipientId]'s point of view. Pure; needs tr_TR date formatting for
/// [NotificationType.timeChosen].
List<TextSegment> notificationText(
  AppNotification n, {
  required String eventTitle,
  required String actorName,
  required String recipientId,
}) {
  TextSegment b(String text) => TextSegment(text, bold: true);
  TextSegment t(String text) => TextSegment(text);
  String money(String key) =>
      Money(n.number(key) ?? 0).format(alwaysCents: true);

  final sentence = switch (n.type) {
    NotificationType.memberJoined => [
      b(actorName),
      t(' ${NotificationStrings.joined}'),
    ],
    NotificationType.rsvpChanged => [
      b(actorName),
      t(switch (n.text(NotificationParams.rsvp)) {
        'yes' => ' ${NotificationStrings.saidYes}',
        'no' => ' ${NotificationStrings.saidNo}',
        _ => ' ${NotificationStrings.saidMaybe}',
      }),
    ],
    NotificationType.timeChosen => [
      b(actorName),
      t(' ${NotificationStrings.choseTime} '),
      b(_time(n)),
      t('.'),
    ],
    NotificationType.timeCleared => [
      b(actorName),
      t(' ${NotificationStrings.clearedTime}'),
    ],
    NotificationType.taskClaimed => [
      b(actorName),
      t(
        ' "${n.text(NotificationParams.taskTitle) ?? ''}" ${NotificationStrings.claimedTask}',
      ),
    ],
    NotificationType.expenseAdded => [
      b(actorName),
      t(' '),
      b(money(NotificationParams.amount)),
      t(' ${NotificationStrings.addedExpense}'),
    ],
    NotificationType.settlementRecorded =>
      // The payer recorded it: "Mert sana ₺48,33 ödedi." The receiver
      // recorded it: "Mert senden ₺48,33 aldığını kaydetti."
      recipientId == n.text(NotificationParams.toUserId)
          ? [
              b(actorName),
              t(' ${NotificationStrings.paidYou} '),
              b(money(NotificationParams.amount)),
              t(' ${NotificationStrings.paid}'),
            ]
          : [
              b(actorName),
              t(' ${NotificationStrings.receivedFromYou} '),
              b(money(NotificationParams.amount)),
              t(' ${NotificationStrings.received}'),
            ],
    NotificationType.eventFinished => [t(NotificationStrings.finished)],
    NotificationType.photosAdded => [
      b(actorName),
      t(
        ' ${n.number(NotificationParams.count) ?? 0} ${NotificationStrings.addedPhotos}',
      ),
    ],
  };
  return [b(eventTitle), t(' · '), ...sentence];
}

String _time(AppNotification n) {
  final raw = n.text(NotificationParams.time);
  final time = raw == null ? null : DateTime.tryParse(raw);
  return time == null ? '' : formatEventTime(time);
}

/// Plain text of [segments].
String plainText(List<TextSegment> segments) =>
    segments.map((s) => s.text).join();
