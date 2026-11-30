import '../domain/profile_name.dart';
import '../domain/profile_stats.dart';

/// All user-visible strings of the profile feature.
abstract final class ProfileStrings {
  static const title = 'Profilim';

  /// Screen readers: the avatar with a photo.
  static const photoLabel = 'Profil fotoğrafı';

  static const edit = 'Profili düzenle';
  static const loadError = 'Profil bilgilerin yüklenemedi.';

  static String stat(ProfileStat stat) => switch (stat) {
    ProfileStat.events => 'Etkinlik',
    ProfileStat.owned => 'Düzenlediğim',
    ProfileStat.doneTasks => 'Tamamlanan görev',
    ProfileStat.friends => 'Arkadaş',
  };

  /// Screen readers: "Etkinlik, 5".
  static String statLabel(ProfileStat stat, int count) =>
      '${ProfileStrings.stat(stat)}, $count';

  static const myEvents = 'Etkinliklerim';
  static const seeAll = 'Tümünü gör';
  static const noEvents = 'Yaklaşan etkinliğin yok.';
  static const planEvent = 'Etkinlik planla';

  static const account = 'Hesap';
  static const changePassword = 'Şifre değiştir';
  static const blocked = 'Engellenenler';
  static const friendCode = 'Arkadaş kodum';

  static const app = 'Uygulama';
  static const about = 'Hakkında';
  static const animations = 'Animasyonlar';
  static const animationsBody =
      'Uygulama, telefonundaki "Animasyonları kaldır" ayarına uyar: ayar '
      'açıkken ekran geçişleri ve hareketler kapanır.\n\n'
      'Ayarı telefonunun erişilebilirlik ayarlarında bulabilirsin.';
  static const aboutBody =
      'Arkadaşlarınla etkinlik planlamak için: zamanı oylayın, görevleri '
      've masrafları paylaşın, anılarınızı bir arada tutun.';
  static String version(String version) => 'Sürüm $version';
  static const licenses = 'Açık kaynak lisansları';

  static const signOut = 'Çıkış yap';
  static const signOutTitle = 'Çıkış yapılsın mı?';
  static const signOutBody =
      'Tekrar kullanmak için e-posta ve şifrenle giriş yapman gerekir.';
  static const cancel = 'Vazgeç';

  // Debug builds only.
  static const developer = 'Geliştirici';
  static const switchUser = 'Kullanıcı değiştir (debug)';

  // Edit.
  static const nameLabel = 'Ad soyad';
  static const nameHint = 'Adın ve soyadın';
  static String nameCounter(int length) => '$length/${ProfileName.max}';
  static String nameError(ProfileNameError error) => switch (error) {
    ProfileNameError.required => 'Ad soyad gerekli.',
    ProfileNameError.tooLong => 'En fazla ${ProfileName.max} karakter.',
  };
  static const save = 'Kaydet';
  static const saved = 'Profilin güncellendi.';
  static const changePhoto = 'Fotoğrafı değiştir';
  static const addPhoto = 'Fotoğraf ekle';
  static const fromGallery = 'Galeriden seç';
  static const fromCamera = 'Fotoğraf çek';
  static const removePhoto = 'Fotoğrafı kaldır';
  static const pickFailed = 'Fotoğraf seçilemedi. Lütfen tekrar dene.';
  static const discardTitle = 'Değişiklikler kaydedilmedi';
  static const discardBody = 'Şimdi çıkarsan yaptığın değişiklikler kaybolur.';
  static const discard = 'Kaydetmeden çık';
  static const keepEditing = 'Düzenlemeye dön';

  // Password.
  static const newPassword = 'Yeni şifre';
  static const newPasswordRepeat = 'Yeni şifre (tekrar)';
  static const passwordBody =
      'Yeni şifreni iki kez yaz. Bir sonraki girişinde bu şifreyi '
      'kullanacaksın.';
  static const passwordSave = 'Şifreyi güncelle';
  static const passwordSaved = 'Şifren güncellendi.';
}
