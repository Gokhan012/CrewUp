import '../../memory_stories/presentation/memory_stories_strings.dart';
import '../domain/app_notification.dart';
import '../domain/notification_failure.dart';

/// All user-visible strings of notifications. Sentences are suffix-free so
/// any name or title fits.
abstract final class NotificationStrings {
  static const title = 'Bildirimler';
  static const all = 'Tümü';
  static const events = 'Etkinlikler';
  static const memories = 'Anılar';
  static const markAllRead = 'Tümünü okundu say';
  static const unread = 'Okunmadı';
  static const noAccess = 'Bu etkinliğe artık erişemiyorsun.';
  static const deleted = 'Bildirim silindi.';
  static const actionFailed = 'İşlem tamamlanamadı, tekrar dene.';
  static const loadError = 'Bildirimler yüklenemedi.';
  static const retry = 'Tekrar dene';

  static String empty(NotificationGroup? group) => switch (group) {
    null => 'Henüz bildirimin yok.',
    NotificationGroup.events => 'Etkinliklerle ilgili bildirimin yok.',
    NotificationGroup.memories => 'Yeni anı bildirimin yok.',
  };

  static String day(NotificationDay day) => switch (day) {
    NotificationDay.today => 'Bugün',
    NotificationDay.yesterday => 'Dün',
    NotificationDay.thisWeek => 'Bu Hafta',
    NotificationDay.older => 'Daha Eski',
  };

  /// "99+" above 99.

  // Sentences after "<Etkinlik> · ". {actor} is bold.
  static const joined = 'etkinliğe katıldı.';
  static const saidYes = 'katılıyorum dedi.';
  static const saidMaybe = 'belki dedi.';
  static const saidNo = 'katılmıyorum dedi.';
  static const choseTime = 'zamanı seçti:';
  static const clearedTime = 'seçilen zamanı geri aldı, oylama yeniden açık.';
  static const claimedTask = 'görevini üstlendi.';
  static const addedExpense = 'tutarında harcama ekledi.';
  static const paidYou = 'sana';
  static const paid = 'ödedi.';
  static const receivedFromYou = 'senden';
  static const received = 'aldığını kaydetti.';
  static const addedPhotos = 'fotoğraf ekledi.';
  static const finished =
      'Etkinlik tamamlandı. ${MemoryStoriesStrings.name} hazır!';

  static String failure(NotificationFailure failure) => switch (failure) {
    NotificationNotFound() => 'Bildirim bulunamadı.',
    NotificationRecipientOnly() => 'Bu bildirim sana ait değil.',
    UnknownNotificationFailure() =>
      'Bir şeyler ters gitti. Lütfen tekrar dene.',
  };
}
