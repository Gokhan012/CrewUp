import '../domain/day_part.dart';

/// All user-visible strings of the home feature.
abstract final class HomeStrings {
  static String greeting(DayPart part) => switch (part) {
    DayPart.morning => 'Günaydın',
    DayPart.afternoon => 'İyi günler',
    DayPart.evening => 'İyi akşamlar',
  };

  static const tagline =
      'Yeni etkinlikler planla, anılarını paylaş ve arkadaşlarınla daha '
      'fazlasını yaşa.';

  static const signOut = 'Çıkış Yap';
  static const account = 'Hesabım';
  static const search = 'Arama';
  static const notifications = 'Bildirimler';

  static const navHome = 'Ana Sayfa';
  static const navEvents = 'Etkinlikler';
  static const navMessages = 'Mesajlar';
  static const navFriends = 'Arkadaşlar';
  static const navCreate = 'Oluştur';

  /// Screen readers: "Arkadaşlar, 3 yeni".
  static String navWithBadge(String label, int count) => '$label, $count yeni';
  static const createEvent = 'Etkinlik Oluştur';

  static const invites = 'Etkinlik Davetleri';
  static const noInvites = 'Bekleyen davetin yok.';
  static String invitedBy(String name) => '$name seni etkinliğe davet etti.';
  static const decline = 'Reddet';
  static const accept = 'Katıl';

  static const upcoming = 'Yaklaşan Etkinlikler';
  static const allEvents = 'Tüm Etkinlikler';
  static const noUpcoming =
      'Yaklaşan etkinliğin yok. Ortadaki + ile yeni bir etkinlik oluştur ya '
      'da bir davet koduyla katıl.';

  static const highlights = 'Öne Çıkanlar';

  static const debugSwitchUser = 'Kullanıcı değiştir (debug)';
}
