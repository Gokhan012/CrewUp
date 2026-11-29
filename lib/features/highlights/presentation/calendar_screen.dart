import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/clock.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../events/domain/event_member.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../domain/calendar.dart';
import 'highlight_page.dart';
import 'highlights_strings.dart';

/// "Etkinlik Takvimim": a month grid with my events on their chosen
/// days, the selected day's events below it, and the events whose time is
/// still being voted on.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _selected = dayOf(ref.read(clockProvider)());
  late DateTime _month = DateTime(_selected.year, _selected.month);

  void _moveMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    return HighlightPage<List<MyEvent>>(
      title: HighlightsStrings.calendarTitle,
      value: ref.watch(myEventsProvider),
      onRetry: () => ref.invalidate(myEventsProvider),
      children: (all) {
        final byDay = eventsByDay(all);
        final onDay = byDay[_selected] ?? const <MyEvent>[];
        final voted = eventsBeingVoted(all, now);
        return [
          _MonthCard(
            month: _month,
            today: dayOf(now),
            selected: _selected,
            counts: {for (final e in byDay.entries) e.key: e.value.length},
            onMove: _moveMonth,
            onSelect: (day) => setState(() => _selected = day),
          ),
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(
            key: const ValueKey('calendar-selected-day'),
            icon: Icons.today_outlined,
            title: HighlightsStrings.day(_selected),
          ),
          if (onDay.isEmpty)
            const Text(
              HighlightsStrings.noEventsOnDay,
              style: AppTextStyles.bodySecondary,
            ),
          ..._cards(context, onDay, 'calendar-day'),
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(
            icon: Icons.how_to_vote_outlined,
            title: HighlightsStrings.beingVoted,
            badge: voted.length,
          ),
          if (voted.isEmpty)
            const EmptyState(
              icon: Icons.event_available_outlined,
              message: HighlightsStrings.noneBeingVoted,
            ),
          ..._cards(context, voted, 'calendar-voted'),
        ];
      },
    );
  }

  List<Widget> _cards(BuildContext context, List<MyEvent> events, String s) => [
    for (final e in events) ...[
      EventCard(
        key: ValueKey('$s-${e.event.id}'),
        event: e.event,
        heroTag: eventHeroTag(s, e.event.id),
        onTap: () => context.push(
          AppRoutes.event(e.event.id),
          extra: eventHeroTag(s, e.event.id),
        ),
        trailing: RsvpChip(rsvp: e.membership.rsvp),
      ),
      const SizedBox(height: AppSpacing.md),
    ],
  ];
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.month,
    required this.today,
    required this.selected,
    required this.counts,
    required this.onMove,
    required this.onSelect,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selected;

  /// Events per day.
  final Map<DateTime, int> counts;
  final void Function(int delta) onMove;
  final void Function(DateTime day) onSelect;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: const ValueKey('calendar-month'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.md,
      ),
      // The ripple of the day cells draws on this, above the card color.
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  key: const ValueKey('calendar-previous'),
                  tooltip: HighlightsStrings.previousMonth,
                  onPressed: () => onMove(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    HighlightsStrings.month(month),
                    key: const ValueKey('calendar-month-title'),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.title,
                  ),
                ),
                IconButton(
                  key: const ValueKey('calendar-next'),
                  tooltip: HighlightsStrings.nextMonth,
                  onPressed: () => onMove(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                for (final name in HighlightsStrings.weekdays)
                  Expanded(
                    child: ExcludeSemantics(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(name, style: AppTextStyles.label),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final week in monthGrid(month))
              Row(
                children: [
                  for (final day in week)
                    Expanded(
                      child: day == null
                          ? const SizedBox(height: _DayCell.height)
                          : _DayCell(
                              day: day,
                              count: counts[day] ?? 0,
                              isToday: day == today,
                              isSelected: day == selected,
                              onTap: () => onSelect(day),
                            ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.count,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });

  /// The tap target's height. Its width is the whole grid column (on a
  /// 320 dp phone 7 columns leave about 37 dp each), so neighbouring days
  /// leave no dead space between them; the circle inside stays smaller.
  static const height = 48.0;

  final DateTime day;
  final int count;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? Colors.white : AppColors.textPrimary;
    return Semantics(
      button: true,
      selected: isSelected,
      label: HighlightsStrings.daySemantics(day, count),
      excludeSemantics: true,
      // The whole cell is the hit area; only the ripple is round.
      child: InkResponse(
        key: ValueKey('calendar-day-${day.year}-${day.month}-${day.day}'),
        highlightShape: BoxShape.circle,
        radius: height / 2,
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? AppColors.accent : null,
                border: isToday && !isSelected
                    ? Border.all(color: AppColors.accent, width: 1.5)
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${day.day}',
                      style: AppTextStyles.body.copyWith(
                        color: color,
                        fontWeight: count > 0 || isToday
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (count > 0)
                    Container(
                      key: ValueKey(
                        'calendar-dot-${day.year}-${day.month}-${day.day}',
                      ),
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected ? Colors.white : AppColors.tileOrange,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
