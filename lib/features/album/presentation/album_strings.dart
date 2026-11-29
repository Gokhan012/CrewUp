import '../domain/photo.dart';
import '../domain/photo_failure.dart';

/// All user-visible strings of the album feature.
abstract final class AlbumStrings {
  static const album = 'Albüm';
  static const memories = 'Anılar';
  static const allMemories = 'Tüm Anılar';
  static const noMemories = 'Henüz fotoğraflı bir etkinliğin yok.';
  static String photoCount(int count) => '$count fotoğraf';
  static const noPhotos = 'Henüz fotoğraf yok.';
  static const loadError = 'Fotoğraflar yüklenemedi.';
  static const noPhotosHint =
      'Etkinlikten fotoğrafları ekle; herkes albümde ve hikâyelerde görsün.';

  static const filterAll = 'Tümü';
  static const filterMine = 'Benimkiler';
  static const addPhotos = 'Fotoğraf Ekle';
  static const gallery = 'Galeri';
  static const camera = 'Kamera';
  static String uploading(int count) => '$count fotoğraf yükleniyor…';
  static String uploaded(int count) => '$count fotoğraf eklendi.';
  static const tooMany =
      'Tek seferde en fazla ${PhotoRules.maxPerUpload} fotoğraf ekleyebilirsin.';
  static const pickFailed = 'Fotoğraf seçilemedi. Lütfen tekrar dene.';

  static const back = 'Geri';
  static const close = 'Kapat';

  /// Screen readers, album grid: "Fotoğraf 3, Mert yükledi".
  static String photoSemantics(int number, String uploader) => uploader.isEmpty
      ? 'Fotoğraf $number'
      : 'Fotoğraf $number, $uploader yükledi';

  /// Screen readers, home "Anılar" card: "Ev Partisi, Mert, 21 Kas".
  static String storySemantics(String event, String uploader, String date) =>
      [event, uploader, date].where((p) => p.isNotEmpty).join(', ');
  static const menu = 'Fotoğraf menüsü';
  static const delete = 'Sil';
  static const cancel = 'Vazgeç';
  static const deleteTitle = 'Fotoğraf silinsin mi?';
  static const deleteBody = 'Fotoğraf albümden kalıcı olarak silinecek.';
  static const deleted = 'Fotoğraf silindi.';

  static String failure(PhotoFailure failure) => switch (failure) {
    PhotoNotFound() => 'Fotoğraf bulunamadı.',
    PhotoMembersOnly() => 'Bunun için etkinliğin üyesi olmalısın.',
    PhotoDeclinedMember() => 'Katılmıyorum dediğin için fotoğraf ekleyemezsin.',
    PhotoUploaderOnly() => 'Bu fotoğrafı yalnızca ekleyen kişi silebilir.',
    TooManyPhotosInUpload() => tooMany,
    AlbumFull() =>
      'Albüm dolu: bir etkinlikte en fazla ${PhotoRules.maxPerEvent} '
          'fotoğraf olabilir.',
    PhotoNetworkFailure() =>
      'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.',
    UnknownPhotoFailure() => 'Bir şeyler ters gitti. Lütfen tekrar dene.',
  };
}
