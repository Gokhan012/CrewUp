import 'package:intl/intl.dart';

String formatEventTime(DateTime time) =>
    DateFormat("d MMM, EEE '•' HH:mm", 'tr_TR').format(time);

String formatShortDate(DateTime time) =>
    DateFormat('d MMM', 'tr_TR').format(time);
