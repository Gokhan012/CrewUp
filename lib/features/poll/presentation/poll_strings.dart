import '../domain/poll.dart';
import '../domain/poll_failure.dart';

/// All user-visible strings of the time poll.
abstract final class PollStrings {
  static const title = 'Zaman Oylaması';
  static const vote = 'Oyla';
  static const leader = 'Önde';
  static const chosen = 'Seçilen zaman';
  static const chosenBadge = 'Seçildi';
  static const noOptions = 'Henüz zaman seçeneği yok.';
  static const noVotes = 'Henüz oy yok.';
  static const closedHint = 'Oylama kapandı.';

  static String optionCount(int count) => '$count seçenek';
  static String voteCount(int count) => '$count oy';
  static String leading(String time, int votes) => 'Önde: $time · $votes oy';

  static const myVote = 'Bu zaman bana uyar';
  static const removeMyVote = 'Oyumu geri al';
  static const addOption = 'Seçenek Ekle';
  static const deleteOption = 'Seçeneği sil';
  static const choose = 'Bu Zamanı Seç';
  static const clearChoice = 'Seçimi Geri Al';
  static const cancel = 'Vazgeç';
  static const delete = 'Sil';
  static const confirmChoose = 'Seç';
  static const confirmClear = 'Geri Al';

  static const ownerHint =
      'Uygun gördüğün her zamanı işaretle. Oylamayı sen bitirirsin.';
  static const memberHint =
      'Sana uyan tüm zamanları işaretle; düzenleyen en uygununu seçecek.';
  static const emptyOwner =
      'Birkaç zaman seçeneği ekle; üyeler kendilerine uyanları işaretlesin, '
      'sen de en çok oyu alanı seç.';
  static const emptyMember = 'Düzenleyen henüz zaman seçeneği eklemedi.';

  static const deleteTitle = 'Seçenek silinsin mi?';
  static String deleteBody(String time) =>
      '$time seçeneği ve verilen oylar silinecek.';
  static const chooseTitle = 'Bu zamanı seçmek istiyor musun?';
  static String chooseBody(String time) =>
      '$time\n\nSeçtikten sonra oylama kapanır; gerekirse seçimi geri '
      'alabilirsin.';
  static const clearTitle = 'Seçim geri alınsın mı?';
  static const clearBody =
      'Etkinliğin zamanı yeniden "Tarih oylanıyor" olur ve oylama açılır.';

  static const optionAdded = 'Seçenek eklendi.';
  static const timeChosen = 'Etkinlik zamanı seçildi.';

  static String failure(PollFailure failure) => switch (failure) {
    PollItemNotFound() => 'Seçenek bulunamadı.',
    PollOwnerOnly() =>
      'Bu işlemi yalnızca etkinliği düzenleyen kişi yapabilir.',
    PollMembersOnly() => 'Oy vermek için etkinliğin üyesi olmalısın.',
    PollClosed() => 'Zaman seçildiği için oylama kapalı.',
    InvalidTimeOption(:final reason) => optionError(reason),
    PollNetworkFailure() =>
      'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.',
    UnknownPollFailure() => 'Bir şeyler ters gitti. Lütfen tekrar dene.',
  };

  static String optionError(TimeOptionError error) => switch (error) {
    TimeOptionError.inPast => 'Geçmiş bir zaman seçilemez.',
    TimeOptionError.duplicate => 'Bu zaman zaten bir seçenek olarak var.',
    TimeOptionError.tooMany =>
      'En fazla ${PollRules.maxOptions} seçenek eklenebilir.',
  };
}
