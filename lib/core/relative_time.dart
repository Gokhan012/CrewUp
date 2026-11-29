import 'core_strings.dart';
import 'formatters.dart';

/// "az önce", "12 dk önce", "22 sa önce", "3 gün önce", then a date
/// ("20 Eyl") from 7 days on. Future times read as "az önce".
String relativeTime(DateTime time, DateTime now) {
  final diff = now.difference(time);
  if (diff.inMinutes < 1) return CoreStrings.justNow;
  if (diff.inHours < 1) return CoreStrings.minutesAgo(diff.inMinutes);
  if (diff.inDays < 1) return CoreStrings.hoursAgo(diff.inHours);
  if (diff.inDays < 7) return CoreStrings.daysAgo(diff.inDays);
  return formatShortDate(time);
}
