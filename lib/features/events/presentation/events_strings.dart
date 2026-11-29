import '../../../core/money.dart';
import '../domain/event.dart';
import '../domain/event_draft.dart';
import '../domain/event_failure.dart';
import '../domain/event_member.dart';
import '../domain/invite_code.dart';

/// All user-visible strings of the events feature.
abstract final class EventsStrings {
  static String category(EventCategory category) => switch (category) {
    EventCategory.picnic => 'Piknik',
    EventCategory.camp => 'Kamp',
    EventCategory.birthday => 'Doğum Günü',
    EventCategory.houseParty => 'Ev Partisi',
    EventCategory.movieNight => 'Film Gecesi',
    EventCategory.other => 'Diğer',
  };

  /// Answer buttons on the detail screen.
  static String rsvpAction(Rsvp rsvp) => switch (rsvp) {
    Rsvp.yes => 'Katılıyorum',
    Rsvp.maybe => 'Belki',
    Rsvp.no => 'Katılmıyorum',
    Rsvp.pending => 'Bekliyor',
  };

  /// Status chips next to members.
  static String rsvpStatus(Rsvp rsvp) => switch (rsvp) {
    Rsvp.yes => 'Katılıyor',
    Rsvp.maybe => 'Belki',
    Rsvp.no => 'Katılmıyor',
    Rsvp.pending => 'Bekliyor',
  };

  // Common
  static const timeBeingVoted = 'Tarih oylanıyor';
  static const finished = 'Tamamlandı';
  static const notFound = 'Etkinlik bulunamadı.';
  static const notFoundBody =
      'Bu etkinlik silinmiş olabilir ya da artık üyesi değilsin.';
  static const loadError = 'Yüklenemedi. Lütfen tekrar dene.';
  static const cancel = 'Vazgeç';
  static const owner = 'Düzenleyen';

  // Form
  static const editTitle = 'Etkinliği Düzenle';
  static const titleLabel = 'Etkinlik adı';
  static const titleHint = 'Örn. Hafta Sonu Pikniği';
  static const descriptionLabel = 'Açıklama (isteğe bağlı)';
  static const descriptionHint = 'Detayları yaz: ne yapacağız, ne getirelim?';
  static const locationLabel = 'Yer (isteğe bağlı)';
  static const locationHint = 'Örn. Belgrad Ormanı';
  static const categoryLabel = 'Kategori';
  static const budgetLabel = 'Kişi başı tahmini bütçe (isteğe bağlı)';
  static const budgetHint = 'Örn. 450 veya 450,50';
  static const budgetInvalid =
      'Geçerli bir tutar gir (örn. 450 veya 1.234,50).';
  static const saveButton = 'Kaydet';
  static const saved = 'Değişiklikler kaydedildi.';

  static String fieldError(EventFieldError error) => switch (error) {
    EventFieldError.titleRequired => 'Etkinlik adı gerekli.',
    EventFieldError.titleTooShort =>
      'Etkinlik adı en az ${EventDraft.titleMin} karakter olmalı.',
    EventFieldError.titleTooLong =>
      'Etkinlik adı en fazla ${EventDraft.titleMax} karakter olabilir.',
    EventFieldError.descriptionTooLong =>
      'Açıklama en fazla ${EventDraft.descriptionMax} karakter olabilir.',
    EventFieldError.locationTooLong =>
      'Yer en fazla ${EventDraft.locationMax} karakter olabilir.',
  };

  // Detail
  static String budgetLine(Money perPerson, Money total) =>
      'Tahmini bütçe: kişi başı ${perPerson.format()} · '
      'toplam ~${total.format()}';
  static const inviteCode = 'Davet Kodu';
  static const inviteCodeHint = 'Arkadaşların bu kodla etkinliğe katılabilir.';
  static const copyCode = 'Kodu kopyala';
  static const codeCopied = 'Davet kodu kopyalandı.';
  static const invite = 'Davet Et';
  static const myRsvp = 'Katılım durumun';
  static const members = 'Katılımcılar';
  static const menu = 'Etkinlik menüsü';
  static const edit = 'Düzenle';
  static const delete = 'Sil';
  static const leave = 'Etkinlikten Ayrıl';
  static const deleteTitle = 'Etkinlik silinsin mi?';
  static const deleteBody =
      'Etkinlik ve tüm katılımcı bilgileri kalıcı olarak silinecek.';
  static const leaveTitle = 'Etkinlikten ayrılmak istiyor musun?';
  static const leaveBody =
      'Tekrar katılmak için davet kodunu yeniden girmen gerekir.';
  static const deleted = 'Etkinlik silindi.';
  static const complete = 'Etkinliği Tamamla';
  static const reopen = 'Tekrar Aç';
  static const summary = 'Özet';
  static const seeSummary = 'Özeti Gör';
  static const completeTitle = 'Etkinlik tamamlansın mı?';
  static const completeBody =
      'Etkinlik "Tamamlandı" olarak işaretlenir ve yaklaşan etkinliklerden '
      'çıkar. İstediğin zaman tekrar açabilirsin.';
  static const reopenTitle = 'Etkinlik tekrar açılsın mı?';
  static const reopenBody =
      'Etkinlik yeniden "Planlandı" olur (seçilen tarihi geçmediyse).';
  static const left = 'Etkinlikten ayrıldın.';

  static String inviteText({
    required String ownerFirstName,
    required String title,
    required String code,
  }) =>
      '$ownerFirstName seni "$title" etkinliğine davet ediyor! '
      'CrewUp uygulamasını aç,"Kodla Katıl"a dokun ve şu kodu gir: '
      '$code';

  // Join
  static const joinTitle = 'Kodla Katıl';
  static const joinBody =
      'Arkadaşının paylaştığı 6 karakterli davet kodunu gir.';
  static const codeHint = 'ABC234';
  static const checkCode = 'Kodu Kontrol Et';
  static const join = 'Katıl';
  static const codeNotFound =
      'Bu koda ait bir etkinlik bulunamadı. Kodu kontrol edip tekrar dene.';

  static String organizedBy(String name) => 'Düzenleyen: $name';
  static String memberCount(int count) => '$count katılımcı';

  // List
  static const eventsTitle = 'Etkinlikler';
  static const filterAll = 'Tümü';
  static const filterOwned = 'Düzenlediklerim';
  static const filterJoined = 'Katıldıklarım';
  static const emptyTitle = 'Henüz bir etkinliğin yok';
  static const emptyBody =
      'Yeni bir etkinlik oluştur ya da arkadaşının davet koduyla katıl.';
  static const emptyFilter = 'Bu filtrede etkinlik yok.';
  static const createEvent = 'Etkinlik Oluştur';

  // Failures
  static String failure(EventFailure failure) => switch (failure) {
    EventNotFound() => notFound,
    NotEventOwner() =>
      'Bu işlemi yalnızca etkinliği düzenleyen kişi yapabilir.',
    NotEventMember() => 'Bu etkinliğin üyesi değilsin.',
    OwnerCannotLeave() =>
      'Düzenleyen etkinlikten ayrılamaz; istersen etkinliği silebilirsin.',
    LeaveWithOpenBalance() => 'Bakiyen sıfırlanmadan etkinlikten ayrılamazsın.',
    InvalidInviteCode(:final reason) => inviteCodeError(reason),
    InvalidEventInput() => 'Etkinlik bilgilerini kontrol et.',
    NetworkEventFailure() =>
      'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.',
    UnknownEventFailure() => 'Bir şeyler ters gitti. Lütfen tekrar dene.',
  };

  static String inviteCodeError(InviteCodeError error) => switch (error) {
    InviteCodeError.empty => 'Davet kodunu gir.',
    InviteCodeError.invalidCharacters =>
      'Kodda geçersiz karakter var. Kodlarda 0, O, 1, I ve L kullanılmaz.',
    InviteCodeError.wrongLength =>
      'Davet kodu ${InviteCode.length} karakter olmalı.',
  };
}
