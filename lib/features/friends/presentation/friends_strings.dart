import '../domain/friend.dart';
import '../domain/friend_groups.dart';
import '../domain/friendship.dart';

/// All user-visible strings of the friends tab.
abstract final class FriendsStrings {
  static const title = 'Arkadaşlar';
  static const addFriend = 'Arkadaş ekle';
  static const moreActions = 'Diğer işlemler';
  static const blockedList = 'Engellenenler';

  // Sections.
  static const myFriends = 'Arkadaşlarım';
  static const requests = 'İstekler';
  static const discover = 'Keşfet';
  static String myFriendsCount(int n) => '$myFriends ($n)';

  // Arkadaşlarım.
  static const searchHint = 'Arkadaşlarında ara';
  static const clearSearch = 'Aramayı temizle';
  static String filter(FriendFilter filter) => switch (filter) {
    FriendFilter.all => 'Tümü',
    FriendFilter.favorites => 'Favoriler',
    FriendFilter.sharedEvents => 'Ortak etkinlik',
    FriendFilter.groups => 'Gruplar',
  };
  static const noFriends =
      'Henüz arkadaşın yok. Arkadaş ekle ya da arkadaş kodunu paylaş.';
  static const shareMyCode = 'Arkadaş kodunu paylaş';
  static const noMatch = 'Bu isimde bir arkadaşın yok.';
  static const noFavorites =
      'Favori arkadaşın yok. Bir arkadaşın yanındaki yıldıza dokun.';
  static const noShared = 'Ortak etkinliğin olan bir arkadaşın yok.';
  static const searchUsers = 'Kullanıcılarda ara';
  static const users = 'Kullanıcılar';
  static const searchTooShort = 'Kullanıcı aramak için en az 2 harf yaz.';
  static const noUsers = 'Bu isimde bir kullanıcı bulunamadı.';
  static String sharedSummary(int count, String? last) => count == 0
      ? 'Henüz ortak etkinlik yok'
      : last == null
      ? '$count ortak etkinlik'
      : '$count ortak etkinlik · Son: $last';
  static const favorite = 'Favorilere ekle';
  static const unfavorite = 'Favorilerden çıkar';
  static const message = 'Mesaj gönder';
  static const inviteToEvent = 'Etkinliğe davet et';
  static const planEvent = 'Etkinlik planla';

  // Gruplar.
  static const groups = 'Gruplar';
  static const newGroup = 'Yeni grup';
  static const editGroup = 'Grubu düzenle';
  static const groupName = 'Grup adı';
  static const groupNameHint = 'Örn. Piknik ekibi';
  static const groupMembers = 'Üyeler';
  static String memberCount(int n) => '$n kişi';
  static String membersChosen(int n) =>
      '$n/${FriendGroup.maxMembers} kişi seçildi';
  static const noGroups =
      'Henüz grubun yok. Sık birlikte buluştuğun arkadaşlarını grupla; '
      'etkinlik oluştururken hepsini birden seç.';
  static const save = 'Kaydet';
  static const deleteGroup = 'Grubu sil';
  static String deleteGroupTitle(String name) => '"$name" silinsin mi?';
  static const deleteGroupBody = 'Grup silinir; arkadaşlıkların kalır.';
  static const delete = 'Sil';
  static const groupSaved = 'Grup kaydedildi.';
  static const groupDeleted = 'Grup silindi.';
  static const pickByGroup = 'Gruba göre seç';

  // İstekler.
  static const incoming = 'Sana gelen';
  static const outgoing = 'Gönderdiğin';
  static const accept = 'Kabul';
  static const decline = 'Reddet';
  static const cancel = 'İptal';
  static const noRequests = 'Bekleyen bir arkadaşlık isteği yok.';
  static const declined = 'İstek reddedildi.';
  static const cancelled = 'İstek geri çekildi.';
  static const undo = 'Geri al';

  // Keşfet.
  static const suggestions = 'Tanıyor olabileceğin kişiler';
  static const noSuggestions = 'Şimdilik öneri yok.';
  static const add = 'Ekle';
  static const requested = 'İstek gönderildi';
  static const hide = 'Gizle';
  static const hidden = 'Öneri gizlendi.';
  static String showHidden(int n) => 'Gizlenenleri göster ($n)';
  static const friendLabel = 'Arkadaşın';
  static const reply = 'Yanıtla';

  /// "Selin ortak arkadaşın", "Selin ve Mert ortak arkadaşın",
  /// "Selin ve 2 kişi daha ortak arkadaşın", or the shared event.
  static String reason(Suggestion s) {
    final names = s.mutualNames;
    if (names.isNotEmpty) {
      final rest = s.mutualFriends - 1;
      if (rest <= 0) return '${names.first} ortak arkadaşın';
      if (rest == 1 && names.length > 1) {
        return '${names[0]} ve ${names[1]} ortak arkadaşın';
      }
      return '${names.first} ve $rest kişi daha ortak arkadaşın';
    }
    if (s.mutualFriends > 0) return mutualCount(s.mutualFriends);
    if (s.sharedEventTitle case final title?) {
      return '$title etkinliğinde birliktesiniz';
    }
    return sharedCount(s.sharedEvents);
  }

  // Arkadaş ekle.
  static const byName = 'İsimle ara';
  static const byNameHint = 'Ad soyad';
  static const myCode = 'Arkadaş kodun';
  static const myCodeBody =
      'Bu kodu paylaş; arkadaşın kodu girince sana istek gönderilir.';
  static const copyCode = 'Kodu kopyala';
  static const shareCode = 'Kodu paylaş';
  static const codeCopied = 'Arkadaş kodun kopyalandı.';
  static const enterCode = 'Arkadaşının kodu';
  static const enterCodeHint = 'Örn. ABCD EFGH';
  static const sendByCode = 'İstek gönder';
  static String requestSentTo(String name) =>
      'Arkadaşlık isteği gönderildi: $name';
  static const inviteToApp = 'Uygulamaya davet et';
  static const inviteToAppBody =
      'Uygulamada olmayan arkadaşlarına kısa bir davet gönder.';
  static String shareCodeText(String code) =>
      'CrewUp uygulamasında beni arkadaş olarak ekle! '
      'Arkadaş kodum: ${FriendCode.display(code)}';
  static String appInviteText(String code) =>
      'Buluşmalarımızı CrewUp ile planlayalım: zaman '
      'oylaması, kim ne getiriyor, masraf paylaşımı ve fotoğraflar tek '
      'yerde. Uygulamayı kurunca arkadaş kodum: ${FriendCode.display(code)}';

  // Detail.
  static const sendMessage = message;
  static const sharedEvents = 'Ortak etkinlikler';
  static const noSharedEvents = 'Henüz ortak bir etkinliğiniz yok.';
  static const mutualFriends = 'Ortak arkadaşlar';
  static const noMutualFriends = 'Ortak arkadaşınız yok.';
  static const more = moreActions;
  static const unfriend = 'Arkadaşlıktan çıkar';
  static const block = 'Engelle';
  static const notFriend = 'Bu kişi arkadaş listende değil.';
  static const backToFriends = 'Arkadaşlara dön';
  static const replacePlanTitle = 'Yeni bir plan başlatılsın mı?';
  static const replacePlanBody =
      'Kaydedilmemiş bir taslağın var. Yeni plan başlatırsan taslak silinir.';
  static const replacePlan = 'Yeni başlat';

  // Etkinliğe davet et.
  static const inviteTitle = 'Etkinliğe davet et';
  static String inviteBody(String name) =>
      'Hangi etkinliklerine davet edeceksin? $name, cevabı beklenen üye '
      'olarak eklenir.';
  static const noInvitable =
      'Davet edebileceğin bir etkinlik yok: düzenlediğin, bitmemiş ve '
      'bu kişinin henüz üyesi olmadığı etkinlikler burada görünür.';
  static String inviteButton(int n) => n == 0 ? 'Davet et' : 'Davet et ($n)';
  static String invitedTo(String title) => '$title: davet edildi';
  static String inviteFailed(String title, String reason) => '$title: $reason';
  static const close = 'Kapat';

  // Engellenenler.
  static const noBlocked = 'Engellediğin kimse yok.';
  static const unblock = 'Engeli kaldır';
  static String unblockTitle(String name) => '$name engeli kaldırılsın mı?';
  static const unblockBody =
      'Tekrar önerilerde görünebilir ve sana istek gönderebilir. '
      'Arkadaşlığınız geri gelmez.';
  static const unblocked = 'Engel kaldırıldı.';
  static String blockedSince(String when) => '$when engellendi';

  static const loadError = 'Arkadaşlar yüklenemedi.';
  static const codeLoadError = 'Arkadaş kodun yüklenemedi.';
  static const retry = 'Tekrar dene';
  static const requestSent = 'Arkadaşlık isteği gönderildi.';
  static const accepted = 'Artık arkadaşsınız.';
  static const unfriended = 'Arkadaşlıktan çıkarıldı.';
  static const blocked = 'Engellendi.';

  static String unfriendTitle(String name) =>
      '$name arkadaşlıktan çıkarılsın mı?';
  static const unfriendBody =
      'Mesaj gönderemezsiniz; yeniden arkadaş olmak için istek gerekir.';
  static String blockTitle(String name) => '$name engellensin mi?';
  static const blockBody =
      'Arkadaşlığınız ve aranızdaki istekler kalkar. Size mesaj gönderemez, '
      'önerilerde görünmez.';
  static const confirmCancel = 'Vazgeç';

  static String mutualCount(int n) => '$n ortak arkadaş';
  static String sharedCount(int n) => '$n ortak etkinlik';

  static String failure(FriendFailure failure) => switch (failure) {
    SelfFriendship() => 'Kendine istek gönderemezsin.',
    UserNotFound() => 'Kullanıcı bulunamadı.',
    FriendshipExists() => 'Aranızda zaten bekleyen bir istek var.',
    RequestNotFound() => 'Bu istek artık yok.',
    NotAddressee() => 'Bu isteği yalnızca alan kişi yanıtlayabilir.',
    NotFriends() => 'Bu kişiyle arkadaş değilsiniz.',
    FriendBlocked() => 'Bu kişiyle etkileşim engellendi.',
    NotEventOwnerToInvite() => 'Yalnızca etkinlik sahibi davet edebilir.',
    EventFinishedForInvite() => 'Etkinlik tamamlanmış.',
    AlreadyEventMember() => 'Zaten etkinlikte.',
    GroupNameInvalid() => 'Grup adı 1-30 karakter olmalı.',
    TooManyGroups() =>
      'En fazla ${FriendGroup.maxGroups} grup oluşturabilirsin.',
    TooManyGroupMembers() =>
      'Bir grupta en fazla ${FriendGroup.maxMembers} kişi olabilir.',
    GroupMemberNotFriend() => 'Gruba yalnızca arkadaşlarını ekleyebilirsin.',
    GroupNotFound() => 'Bu grup artık yok.',
    NotBlocked() => 'Bu kişi engelli değil.',
    InvalidFriendCode() =>
      'Kod geçersiz: 8 karakter olmalı (harf ve rakam, 0/O/1/I/L yok).',
    FriendCodeNotFound() => 'Bu koda ait bir kullanıcı yok.',
    OwnFriendCode() => 'Bu senin kendi kodun.',
    AlreadyFriends() => 'Bu kişiyle zaten arkadaşsınız.',
    UnknownFriendFailure() => 'Bir şeyler ters gitti. Lütfen tekrar dene.',
  };
}
