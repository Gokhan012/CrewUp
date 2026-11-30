/// User-visible strings shared across features.
abstract final class CoreStrings {
  static const appName = 'CrewUp';
  static const appNameTwoLines = 'CrewUp';

  /// Same as `version` in pubspec.yaml (checked by a test).
  static const appVersion = '1.0.0';

  static const comingSoon = 'Yakında';
  static const comingSoonBody = 'Bu bölüm üzerinde çalışıyoruz.';

  static const loadErrorTitle = 'Bir şeyler ters gitti';
  static const retry = 'Tekrar dene';
  static const loading = 'Yükleniyor';

  // Relative times (relativeTime).
  static const justNow = 'az önce';
  static String minutesAgo(int n) => '$n dk önce';
  static String hoursAgo(int n) => '$n sa önce';
  static String daysAgo(int n) => '$n gün önce';

  static const configErrorTitle = 'Yapılandırma hatası';
  static const configErrorBody =
      'SUPABASE_URL ve SUPABASE_PUBLISHABLE_KEY birlikte verilmeli. '
      'İkisini de env.json içine yaz ya da ikisini de kaldır '
      '(sahte verilerle çalışmak için).';

  static const debugLogTitle = 'Hata günlüğü';
  static const debugLogEmpty = 'Henüz kayıt yok.';
  static const debugLogCopy = 'Kopyala';
  static const debugLogCopied = 'Günlük panoya kopyalandı.';
}
