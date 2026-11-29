import 'package:intl/intl.dart';

/// "20 Eyl, Cmt • 11:00". Needs `initializeDateFormatting('tr_TR')`.
String formatEventTime(DateTime time) =>
    DateFormat("d MMM, EEE '•' HH:mm", 'tr_TR').format(time);

/// "23 Kas". Needs `initializeDateFormatting('tr_TR')`.
String formatShortDate(DateTime time) =>
    DateFormat('d MMM', 'tr_TR').format(time);
