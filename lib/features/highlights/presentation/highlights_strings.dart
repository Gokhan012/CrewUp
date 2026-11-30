import 'package:intl/intl.dart';

import '../../../core/money.dart';

abstract final class HighlightsStrings {
  static const calendarTitle = 'Etkinlik Takvimim';
  static const calendarBody = 'Tüm planlarını gör';
  static const tasksTitle = 'Görevlerim';
  static const tasksBody = 'Üstlendiğin görevler';
  static const balancesTitle = 'Hesaplarım';
  static const balancesBody = 'Kime ne ödeyeceksin';
  static const pollsTitle = 'Oylamalar';
  static const pollsBody = 'Oyunu bekleyen tarihler';
  static const memoriesTitle = 'Anılarım';
  static const memoriesBody = 'Biten etkinliklerin';

  static const loadError = 'Bilgiler yüklenemedi.';

  static const weekdays = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
  static const previousMonth = 'Önceki ay';
  static const nextMonth = 'Sonraki ay';

  static String month(DateTime month) =>
      DateFormat('LLLL y', 'tr_TR').format(month);

  static String day(DateTime day) =>
      DateFormat('d MMMM, EEEE', 'tr_TR').format(day);
  static const noEventsOnDay = 'Bu gün için planın yok.';
  static const beingVoted = 'Tarihi oylanıyor';
  static const noneBeingVoted = 'Tarihi oylanan etkinliğin yok.';

  static String daySemantics(DateTime d, int count) =>
      count == 0 ? day(d) : '${day(d)}, $count etkinlik';

  static const noTasks =
      'Üstlendiğin bir görev yok. Etkinliklerin görev listesinden bir görev '
      'üstlenebilirsin.';
  static String openTasks(int open, int all) =>
      open == 0 ? 'Hepsi tamam' : '$open / $all açık';
  static const markDone = 'Tamamlandı olarak işaretle';
  static const markOpen = 'Tamamlanmadı olarak işaretle';
  static const openEventTasks = 'Görev listesini aç';

  static const iOwe = 'Borcun';
  static const owedToMe = 'Alacağın';
  static const net = 'Net';
  static const iPay = 'Kime ödeyeceğim';
  static const paysMe = 'Kim bana ödeyecek';
  static const allSettled = 'Tüm etkinliklerde hesabın kapalı 🎉';
  static String money(Money amount) => amount.format(alwaysCents: true);
  static const you = 'Sen';

  static String transfer(String from, String to, Money amount) =>
      '$from → $to · ${money(amount)}';
  static String balance(Money b) =>
      b.isNegative ? '${money(b.abs())} borçlusun' : '${money(b)} alacaklısın';

  static const noPolls = 'Oyunu bekleyen bir tarih oylaması yok.';
  static String options(int count) => '$count seçenek · oyunu bekliyor';
  static const vote = 'Oy ver';

  static const noMemories =
      'Henüz biten bir etkinliğin yok. Etkinliklerin bitince anıları burada.';
  static String finishedOn(String date) => '$date tarihinde bitti';
}
