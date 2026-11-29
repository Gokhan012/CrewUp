/// All user-visible strings of the memory stories (story cards shown
/// after an event).
abstract final class MemoryStoriesStrings {
  /// The feature's display name: the only place it is written, so it can
  /// be changed here. The texts below use it without Turkish suffixes.
  static const name = 'Anı Hikâyeleri';

  /// One card of [name].
  static const singular = 'Anı Hikâyesi';

  static const watch = '$name İzle';
  static const title = name;
  static const close = 'Kapat';
  static const loadError = 'Anı Hikâyeleri yüklenemedi.';
  static const share = 'Paylaş';
  static const shareAll = 'Tümünü Paylaş';
  static const rendering = 'Kartlar hazırlanıyor…';
  static const shareFailed = 'Kart paylaşılamadı. Lütfen tekrar dene.';
  static const notReady =
      '$name, etkinlik tamamlandığında hazır olur. Biraz sabır!';
  static const appName = 'CrewUp';

  // Home card.
  static const readyHeadline = '$name hazır! 🎉';
  static String readyBody(String title) =>
      '$title nasıl geçti? Hikâyesini izle.';

  // 1. Kapak
  static const coverKicker = singular;
  static const noDate = 'Tarihsiz';
  static String coverDetail(int people) => people == 0
      ? 'Bakalım neler oldu!'
      : '$people kişi, tek plan. Bakalım neler oldu!';
  static const people = 'kişi katıldı';

  // 2. Kazanan zaman
  static const timeKicker = 'Kazanan zaman';
  static const timeHeadline = 'Takvim savaşının galibi';
  static String timeDetail(int options, int votes) =>
      '$options seçenek arasından $votes oyla seçildi';
  static String timeFootnote(int members, int votes) =>
      '$members üyeden $votes kişiye uydu.';

  // 3. Toplam harcama
  static const spendKicker = 'Toplam harcama';
  static const spendHeadline = 'Cüzdanlar konuştu';
  static String spendDetail(int count, String average) =>
      '$count harcama · katılan kişi başı $average';
  static String spendFootnote(String title, String amount, String payer) =>
      'En büyük kalem: $title ($amount, $payer ödedi)';

  // 4. En cömert
  static const generousKicker = 'En cömert';
  static const generousHeadline = 'Kesenin ağzını açan';
  static const generousTieHeadline = 'Cömertlikte berabere';
  static String generousDetail(String amount) =>
      'Toplam $amount ödedi. Alkışlar ona! 👏';
  static String generousTieDetail(String names, String amount) =>
      '$names eşit derecede cömert: her biri $amount ödedi.';

  // 5. Fotoğraf ustası
  static const photoKicker = 'Fotoğraf ustası';
  static const photoHeadline = 'Objektifin arkasındaki isim';
  static const photoTieHeadline = 'Objektif paylaşıldı';
  static String photoDetail(int count, int total) =>
      '$count kare çekti · albümde toplam $total fotoğraf';
  static String photoTieDetail(int count, int total) =>
      'Her biri $count kare çekti · albümde toplam $total fotoğraf';

  // 6. Kim ne getirdi
  static const broughtKicker = 'Kim ne getirdi';
  static const broughtHeadline = 'Görevler tamam!';
  static String broughtDetail(int total, String top) =>
      '$total görev tamamlandı. Liste başı: $top!';
  static String taskCount(int count) => '$count görev';

  // 7. Kapanış
  static const closingKicker = 'Kapanış';
  static const closingHeadline = 'Bir sonrakinde görüşmek üzere!';
  static const settled = 'Hesaplar kapandı ✅';
  static String pending(int count) => '$count ödeme bekliyor';
  static String thanks(String title) =>
      'Teşekkürler $title ekibi, harikaydınız! 💙';

  /// "Ece", "Ece ve Mert", "Ece, Mert ve Selin".
  static String joinNames(List<String> names) => names.length <= 1
      ? names.join()
      : '${names.sublist(0, names.length - 1).join(', ')} ve ${names.last}';
}
