import '../../../core/money.dart';
import '../domain/expense_draft.dart';
import '../domain/expense_failure.dart';
import '../domain/receipt_scan.dart';

abstract final class ExpensesStrings {
  static String money(Money amount) => amount.format(alwaysCents: true);

  static const title = 'Masraflar';
  static const tabExpenses = 'Harcamalar';
  static const tabBalances = 'Bakiyeler';
  static const tabPayments = 'Ödemeler';

  static String total(Money amount) => 'Toplam harcama: ${money(amount)}';
  static String myBalance(Money balance) => balance.isZero
      ? settled
      : balance.isNegative
      ? '${money(-balance)} borçlusun'
      : '${money(balance)} alacaklısın';
  static const settled = 'Hesabın kapalı';

  static String paidBy(String name) => '$name ödedi';
  static String equalAmong(int count) => '$count kişiye eşit';
  static const customSplit = 'Özel bölüşüm';
  static const noExpenses = 'Henüz harcama yok.';
  static const noExpensesHint =
      'Yapılan bir harcamayı ekle; kimin kime ne kadar borçlu olduğunu '
      'uygulama hesaplasın.';
  static const shares = 'Paylar';
  static const note = 'Not';
  static const you = 'Sen';

  static const addExpense = 'Harcama Ekle';
  static const editExpense = 'Harcamayı Düzenle';
  static const titleHint = 'Ne için? Örn. Market alışverişi';
  static const amountHint = 'Tutar, örn. 450 veya 1.234,50';
  static const noteHint = 'Not (isteğe bağlı)';
  static const payer = 'Ödeyen';
  static const split = 'Bölüşüm';
  static const equal = 'Eşit';
  static const custom = 'Özel';
  static const participants = 'Kimler arasında?';
  static const distribute = 'Eşit dağıt';
  static String remaining(Money amount) => 'Kalan: ${money(amount)}';
  static const save = 'Kaydet';
  static const add = 'Ekle';
  static const amountInvalid =
      'Geçerli bir tutar gir (örn. 450 veya 1.234,50).';

  static const scanReceipt = 'Fişten doldur';
  static const scanning = 'Fiş okunuyor…';
  static const fromCamera = 'Fişin fotoğrafını çek';
  static const fromGallery = 'Galeriden seç';
  static String scanFilled(Money total) =>
      'Fişten okundu: ${money(total)}. Kontrol edip kaydet.';
  static const scanNoTotal = 'Fişte toplam tutarı bulamadım, tutarı elle gir.';
  static const scanNothing =
      'Fiş okunamadı. Fişi düz tutup daha net bir fotoğrafla tekrar dene.';
  static String scanError(ReceiptScanError error) => switch (error) {
    ReceiptScanError.quota =>
      'Bugünkü fiş okuma hakkı doldu. Tutarı elle girebilirsin.',
    ReceiptScanError.busy => 'Fiş okuma servisi şu an çok yoğun. Birkaç dakika sonra tekrar dene ya da tutarı elle gir.',
    ReceiptScanError.network => 'Fiş okunamadı: bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.',
    ReceiptScanError.failed => 'Fiş okunurken bir sorun oldu. Tekrar dene.',
  };

  static const edit = 'Düzenle';
  static const delete = 'Sil';
  static const cancel = 'Vazgeç';
  static const deleteTitle = 'Harcama silinsin mi?';
  static String deleteBody(String title) =>
      '"$title" ve payları silinecek; bakiyeler yeniden hesaplanır.';

  static const suggestions = 'Önerilen ödemeler';
  static const suggestionsHint =
      'Sadeleştirilmiş öneri: borçları az sayıda ödemeyle kapatır.';
  static const markPaid = 'Ödendi';
  static const history = 'Ödeme geçmişi';
  static const noHistory = 'Henüz kaydedilmiş ödeme yok.';
  static const allSettled = 'Herkesin hesabı kapalı 🎉';
  static const recordPayment = 'Ödemeyi kaydet';
  static String paymentBody(String from, String to) =>
      '$from → $to. Kısmi ödeme de kaydedebilirsin.';
  static String paymentTooLarge(Money max) =>
      'Tutar 0\'dan büyük ve en fazla ${money(max)} olmalı.';
  static const paymentSaved = 'Ödeme kaydedildi.';
  static const deletePaymentTitle = 'Ödeme kaydı silinsin mi?';
  static const deletePaymentBody = 'Bakiyeler yeniden hesaplanır.';
  static const deletePayment = 'Ödeme kaydını sil';

  static String fieldError(ExpenseFieldError error) => switch (error) {
    ExpenseFieldError.titleRequired => 'Başlık gerekli.',
    ExpenseFieldError.titleTooShort =>
      'Başlık en az ${ExpenseDraft.titleMin} karakter olmalı.',
    ExpenseFieldError.titleTooLong =>
      'Başlık en fazla ${ExpenseDraft.titleMax} karakter olabilir.',
    ExpenseFieldError.amountNotPositive => 'Tutar 0\'dan büyük olmalı.',
    ExpenseFieldError.amountTooLarge =>
      'Tutar en fazla ${ExpenseDraft.maxAmount.format()} olabilir.',
    ExpenseFieldError.noParticipants => 'En az bir kişi seç.',
    ExpenseFieldError.payerNotMember => 'Ödeyen etkinliğin üyesi olmalı.',
    ExpenseFieldError.participantNotMember =>
      'Seçilen herkes etkinliğin üyesi olmalı.',
    ExpenseFieldError.shareNegative => 'Paylar negatif olamaz.',
    ExpenseFieldError.sharesDontSum => 'Paylar toplamı tutara eşit olmalı.',
    ExpenseFieldError.noteTooLong =>
      'Not en fazla ${ExpenseDraft.noteMax} karakter olabilir.',
  };

  static String failure(ExpenseFailure failure) => switch (failure) {
    ExpenseNotFound() => 'Kayıt bulunamadı.',
    ExpenseMembersOnly() => 'Bunun için etkinliğin üyesi olmalısın.',
    ExpenseDeclinedMember() =>
      'Katılmıyorum dediğin için harcama ekleyemezsin.',
    ExpenseCreatorOnly() =>
      'Bu harcamayı yalnızca ekleyen kişi değiştirebilir.',
    InvalidExpenseInput(:final errors) =>
      errors.isEmpty
          ? 'Harcama bilgilerini kontrol et.'
          : fieldError(errors.first),
    SettlementPartiesOnly() =>
      'Ödemeyi yalnızca ödeyen ya da alan kişi kaydedebilir.',
    InvalidSettlement() => 'Ödeme tutarı geçersiz.',
    SettlementCreatorOnly() =>
      'Bu ödeme kaydını yalnızca kaydeden kişi silebilir.',
    ExpenseNetworkFailure() =>
      'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.',
    UnknownExpenseFailure() => 'Bir şeyler ters gitti. Lütfen tekrar dene.',
  };
}
