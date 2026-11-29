import '../domain/event_search.dart';

/// All user-visible strings of search.
abstract final class SearchStrings {
  static const retry = 'Tekrar dene';
  static const title = 'Arama';
  static const hint = 'Etkinlik veya davet kodu ara…';
  static const filters = 'Filtreler';
  static const clearQuery = 'Temizle';
  static const recents = 'Son Aramalar';
  static const clearAll = 'Tümünü Temizle';
  static const removeRecent = 'Aramayı sil';
  static const categories = 'Kategoriler';
  static const noResults = 'Bu aramaya uyan etkinliğin yok.';
  static const noResultsHint =
      'Bir davet kodun varsa etkinliğe kodla katılabilirsin.';

  static const codeFound = 'Bu kodla bir etkinlik bulundu';
  static const codeMine = 'Bu etkinlik listende';
  static const open = 'Aç';
  static const join = 'Katıl';

  static const category = 'Kategori';
  static const status = 'Durum';
  static const role = 'Rol';
  static const clear = 'Temizle';
  static const apply = 'Uygula';

  static String statusLabel(StatusFilter s) => switch (s) {
    StatusFilter.all => 'Tümü',
    StatusFilter.planned => 'Planlanan',
    StatusFilter.finished => 'Tamamlanan',
  };

  static String roleLabel(RoleFilter r) => switch (r) {
    RoleFilter.all => 'Tümü',
    RoleFilter.owned => 'Düzenlediklerim',
    RoleFilter.joined => 'Katıldıklarım',
  };
}
