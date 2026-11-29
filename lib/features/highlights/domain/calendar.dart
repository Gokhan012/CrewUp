import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';
import 'pending_polls.dart';

/// The calendar day (local midnight) of [time].
DateTime dayOf(DateTime time) => DateTime(time.year, time.month, time.day);

/// Events I haven't declined ("Katılmıyorum" hides an event from my plans).
bool _isMine(MyEvent e) => e.membership.rsvp != Rsvp.no;

/// My events with a chosen time, grouped by its day; each day sorted by
/// time. Finished events stay, so past days show what happened.
Map<DateTime, List<MyEvent>> eventsByDay(List<MyEvent> events) {
  final days = <DateTime, List<MyEvent>>{};
  for (final e in events) {
    final time = e.event.chosenTime;
    if (time == null || !_isMine(e)) continue;
    days.putIfAbsent(dayOf(time), () => []).add(e);
  }
  for (final list in days.values) {
    list.sort((a, b) => compareByUpcoming(a.event, b.event));
  }
  return days;
}

/// Planned events (at [now]) whose time is still being voted on.
List<MyEvent> eventsBeingVoted(List<MyEvent> events, DateTime now) =>
    events.where((e) => hasOpenPoll(e, now)).toList()
      ..sort((a, b) => compareByUpcoming(a.event, b.event));

/// The days shown for [month]'s grid, in weeks from Monday to Sunday;
/// null for the cells before the 1st and after the last day.
List<List<DateTime?>> monthGrid(DateTime month) {
  final first = DateTime(month.year, month.month);
  final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
  // DateTime.weekday: Monday = 1 ... Sunday = 7.
  final leading = first.weekday - 1;
  final cells = <DateTime?>[
    for (var i = 0; i < leading; i++) null,
    for (var d = 1; d <= daysInMonth; d++) DateTime(month.year, month.month, d),
  ];
  while (cells.length % 7 != 0) {
    cells.add(null);
  }
  return [for (var i = 0; i < cells.length; i += 7) cells.sublist(i, i + 7)];
}
