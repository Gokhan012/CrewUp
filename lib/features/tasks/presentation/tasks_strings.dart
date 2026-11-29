import '../domain/task.dart';
import '../domain/task_failure.dart';

/// All user-visible strings of the tasks feature.
abstract final class TasksStrings {
  static String category(TaskCategory category) => switch (category) {
    TaskCategory.food => 'Yiyecek',
    TaskCategory.drinks => 'İçecek',
    TaskCategory.equipment => 'Ekipman',
    TaskCategory.transport => 'Ulaşım',
    TaskCategory.other => 'Diğer',
  };

  static const title = 'Görevler';
  static const noTasks = 'Henüz görev yok.';
  static String summary(int claimed, int total, int done) =>
      '$claimed/$total görev üstlenildi · $done tamamlandı';
  static String warningCount(int count) => '$count uyarı';

  static const filterAll = 'Tümü';
  static const filterMine = 'Benimkiler';
  static const filterOpen = 'Boşta';
  static const emptyFilter = 'Bu filtrede görev yok.';
  static const empty = 'Henüz görev yok. İlk görevi sen ekle.';
  static const emptyTemplate =
      'Henüz görev yok. Etkinliğin türüne uygun hazır listeyle başlayabilirsin.';

  static const claim = 'Üstlen';
  static const release = 'Bırak';
  static const markDone = 'Tamamlandı olarak işaretle';
  static const menu = 'Görev menüsü';
  static const edit = 'Düzenle';
  static const delete = 'Sil';
  static const cancel = 'Vazgeç';
  static const deleteTitle = 'Görev silinsin mi?';
  static String deleteBody(String title) => '"$title" listeden silinecek.';

  static const addTask = 'Görev Ekle';
  static const editTask = 'Görevi Düzenle';
  static const titleHint = 'Ne getirilecek? Örn. Mangal kömürü';
  static const noteHint = 'Not (isteğe bağlı), örn. 2 torba';
  static const add = 'Ekle';
  static const save = 'Kaydet';
  static const duplicateHint = 'Bu görev listede zaten var.';

  static const fromTemplate = 'Şablondan Ekle';
  static const addTemplateTasks = 'Şablon görevleri ekle';
  static String templateTitle(String category) => '$category şablonu';
  static const alreadyExists = 'Zaten var';
  static String addCount(int count) =>
      count == 0 ? 'Eklenecek görev yok' : '$count görevi ekle';
  static String added(int count) => '$count görev eklendi.';

  static String moreWarnings(int count) => '$count uyarı daha';
  static const fewerWarnings = 'Daha az göster';

  static String unclaimed(TaskCategory category) =>
      '${TasksStrings.category(category)} kategorisinde kimse görev almamış.';

  /// 'İki kişi "Mangal kömürü" getiriyor: Ece ve Mert.' (the title stays
  /// in quotes, so no case suffix has to be guessed).
  static String duplicate(String title, List<String> names) =>
      '${_capitalizedCount(names.length)} kişi "$title" getiriyor: '
      '${_joinNames(names)}.';

  static String _capitalizedCount(int n) => switch (n) {
    2 => 'İki',
    3 => 'Üç',
    4 => 'Dört',
    5 => 'Beş',
    _ => '$n',
  };

  static String _joinNames(List<String> names) => names.length <= 1
      ? names.join()
      : '${names.sublist(0, names.length - 1).join(', ')} ve ${names.last}';

  static String fieldError(TaskFieldError error) => switch (error) {
    TaskFieldError.titleRequired => 'Görev adı gerekli.',
    TaskFieldError.titleTooShort =>
      'Görev adı en az ${TaskDraft.titleMin} karakter olmalı.',
    TaskFieldError.titleTooLong =>
      'Görev adı en fazla ${TaskDraft.titleMax} karakter olabilir.',
    TaskFieldError.noteTooLong =>
      'Not en fazla ${TaskDraft.noteMax} karakter olabilir.',
  };

  static String failure(TaskFailure failure) => switch (failure) {
    TaskNotFound() => 'Görev bulunamadı.',
    TaskMembersOnly() => 'Bunun için etkinliğin üyesi olmalısın.',
    TaskCreatorOrOwnerOnly() =>
      'Bu görevi yalnızca ekleyen kişi veya düzenleyen değiştirebilir.',
    TaskEventOwnerOnly() =>
      'Şablon görevlerini yalnızca etkinliği düzenleyen ekleyebilir.',
    TaskDeclinedMember() => 'Katılmıyorum dediğin için görev üstlenemezsin.',
    TaskDeclinedCantAdd() => 'Katılmıyorum dediğin için görev ekleyemezsin.',
    TaskAlreadyClaimed() => 'Bu görevi az önce başka biri üstlendi.',
    TaskAssigneeOnly() => 'Bu görevi yalnızca üstlenen kişi bırakabilir.',
    TaskAssigneeOrOwnerOnly() =>
      'Bu görevi yalnızca üstlenen kişi veya düzenleyen işaretleyebilir.',
    TaskDoneCantRelease() =>
      'Tamamlanan görev bırakılamaz; önce işareti kaldır.',
    InvalidTaskInput() => 'Görev bilgilerini kontrol et.',
    TaskNetworkFailure() =>
      'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.',
    UnknownTaskFailure() => 'Bir şeyler ters gitti. Lütfen tekrar dene.',
  };
}
