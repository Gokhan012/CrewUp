import '../domain/message.dart';

abstract final class MessagesStrings {
  static const title = 'Mesajlar';
  static const empty = 'Henüz mesajın yok';
  static const emptyBody =
      'Bir arkadaşının profilinden konuşma başlatabilirsin.';
  static const toFriends = 'Arkadaşlarına git';
  static const newMessage = 'Yeni mesaj';
  static const searchHint = 'Arkadaş adıyla ara';
  static const clearSearch = 'Aramayı temizle';
  static const unreadOnly = 'Okunmamış';
  static const noMatch = 'Aramana uyan konuşma yok.';
  static const noUnread = 'Okunmamış mesajın yok.';
  static const pickFriend = 'Kime yazmak istersin?';
  static const noFriendsToMessage = 'Mesaj göndermek için önce arkadaş ekle.';
  static const loadError = 'Mesajlar yüklenemedi.';
  static const retry = 'Tekrar dene';
  static const you = 'Sen: ';
  static const noMessagesYet = 'Henüz mesaj yok. İlk mesajı sen gönder!';
  static const hint = 'Mesaj yaz';
  static const send = 'Gönder';
  static const sent = 'Gönderildi';
  static const seen = 'Görüldü';
  static const cannotMessage =
      'Bu kişiye mesaj gönderemezsin: arkadaş değilsiniz ya da engellendi.';
  static const today = 'Bugün';
  static const yesterday = 'Dün';

  static String counter(int length) => '$length/${MessageRules.maxLength}';

  static String failure(MessageFailure failure) => switch (failure) {
    CannotMessage() => cannotMessage,
    ConversationNotFound() => 'Bu konuşma bulunamadı.',
    InvalidMessage(:final error) => switch (error) {
      MessageTextError.empty => 'Boş mesaj gönderilemez.',
      MessageTextError.tooLong =>
        'Mesaj en fazla ${MessageRules.maxLength} karakter olabilir.',
    },
    MessageNetworkFailure() =>
      'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.',
    UnknownMessageFailure() => 'Bir şeyler ters gitti. Lütfen tekrar dene.',
  };
}
