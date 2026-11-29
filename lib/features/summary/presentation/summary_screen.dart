import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/skeleton.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/clock.dart';
import '../../../core/money.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_state.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../album/presentation/album_providers.dart';
import '../../album/presentation/album_screen.dart';
import '../../album/presentation/album_strings.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';
import '../../events/presentation/event_styles.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/events_strings.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../../expenses/presentation/expenses_providers.dart';
import '../../expenses/presentation/expenses_strings.dart';
import '../../expenses/presentation/expenses_summary_card.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../../memory_stories/presentation/memory_stories_strings.dart';
import 'summary_strings.dart';

/// "Özet": who came, what was spent, who brought what, and the album.
class SummaryScreen extends ConsumerWidget {
  const SummaryScreen({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    final sources = [
      ref.watch(eventProvider(eventId)),
      ref.watch(eventMembersProvider(eventId)),
      ref.watch(expensesProvider(eventId)),
      ref.watch(settlementsProvider(eventId)),
      ref.watch(tasksProvider(eventId)),
      ref.watch(eventPhotosProvider(eventId)),
    ];
    final event = ref.watch(eventProvider(eventId)).value;
    final members = ref.watch(eventMembersProvider(eventId)).value;
    final expenses = ref.watch(expensesProvider(eventId)).value;
    final balances = ref.watch(eventBalancesProvider(eventId));
    final tasks = ref.watch(tasksProvider(eventId)).value;
    final photos = ref.watch(eventPhotosProvider(eventId)).value;
    final now = ref.watch(clockProvider)();

    Widget body;
    if (sources.any((v) => v.hasError && !v.hasValue)) {
      body = Padding(
        key: const ValueKey('summary-error'),
        padding: AppSpacing.screenPadding,
        child: ErrorState(
          message: EventsStrings.loadError,
          onRetry: () {
            ref.invalidate(eventProvider(eventId));
            ref.invalidate(eventMembersProvider(eventId));
            ref.invalidate(expensesProvider(eventId));
            ref.invalidate(settlementsProvider(eventId));
            ref.invalidate(tasksProvider(eventId));
            ref.invalidate(eventPhotosProvider(eventId));
          },
        ),
      );
    } else if ([members, expenses, balances, tasks, photos].contains(null)) {
      body = const SkeletonList(count: 4);
    } else if (event == null || !members!.any((m) => m.userId == userId)) {
      body = const Padding(
        padding: EdgeInsets.all(20),
        child: EmptyState(
          icon: Icons.event_busy_outlined,
          title: EventsStrings.notFound,
          message: EventsStrings.notFoundBody,
        ),
      );
    } else {
      final attending = [
        for (final m in members)
          if (m.rsvp == Rsvp.yes) m.userId,
      ];
      final total = expenses!.fold(Money.zero, (a, e) => a + e.expense.amount);
      final myBalance = balances![userId] ?? Money.zero;

      body = SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(event: event, finished: event.isFinished(now)),
            if (event.isFinished(now)) ...[
              const SizedBox(height: 16),
              GradientButton(
                label: MemoryStoriesStrings.watch,
                onPressed: () =>
                    context.push(AppRoutes.eventMemoryStories(eventId)),
              ),
            ],
            _Section(
              icon: Icons.groups_outlined,
              title: '${SummaryStrings.attendees} (${attending.length})',
              child: attending.isEmpty
                  ? const _Empty(SummaryStrings.noAttendees)
                  : Wrap(
                      spacing: 14,
                      runSpacing: 12,
                      children: [
                        for (final id in attending)
                          SizedBox(
                            width: 56,
                            child: Column(
                              children: [
                                MemberAvatar(id, size: 44),
                                const SizedBox(height: 4),
                                Text(
                                  ref
                                          .watch(profileProvider(id))
                                          .value
                                          ?.firstName ??
                                      '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.label,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
            _Section(
              icon: Icons.account_balance_wallet_outlined,
              title: ExpensesStrings.title,
              child: expenses.isEmpty
                  ? const _Empty(ExpensesStrings.noExpenses)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Line(
                          SummaryStrings.total,
                          ExpensesStrings.money(total),
                        ),
                        _Line(
                          SummaryStrings.perPerson,
                          ExpensesStrings.money(
                            Money(
                              total.kurus ~/
                                  (attending.isEmpty ? 1 : attending.length),
                            ),
                          ),
                        ),
                        _Line(
                          SummaryStrings.myBalance,
                          ExpensesStrings.myBalance(myBalance),
                          color: balanceColor(myBalance),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => context.push(
                              AppRoutes.eventExpenses(eventId, tab: 2),
                            ),
                            icon: const Icon(Icons.payments_outlined),
                            label: const Text(ExpensesStrings.tabPayments),
                          ),
                        ),
                      ],
                    ),
            ),
            _Section(
              icon: Icons.checklist_rounded,
              title: SummaryStrings.whoBroughtWhat,
              child: _WhoBroughtWhat(tasks: tasks!, attending: attending),
            ),
            _Section(
              icon: Icons.photo_library_outlined,
              title: AlbumStrings.album,
              child: photos!.isEmpty
                  ? const _Empty(AlbumStrings.noPhotos)
                  : InkWell(
                      onTap: () => context.push(AppRoutes.eventAlbum(eventId)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            AlbumStrings.photoCount(photos.length),
                            style: AppTextStyles.bodySecondary,
                          ),
                          const SizedBox(height: 10),
                          PhotoStrip(photos: photos, max: 6),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text(SummaryStrings.title)),
      body: body,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.event, required this.finished});

  final Event event;
  final bool finished;

  @override
  Widget build(BuildContext context) {
    const onColor = Colors.white;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: event.category.color,
        borderRadius: AppRadii.cardRadius,
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(event.category.icon, color: onColor, size: 26),
              const Spacer(),
              Container(
                key: const Key('summary-status'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: onColor.withValues(alpha: 0.22),
                  borderRadius: AppRadii.pillRadius,
                ),
                child: Text(
                  finished ? EventsStrings.finished : SummaryStrings.planned,
                  style: AppTextStyles.label.copyWith(color: onColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            event.title,
            style: AppTextStyles.headline.copyWith(color: onColor),
          ),
          const SizedBox(height: 8),
          IconLine(
            icon: Icons.calendar_today_outlined,
            text: eventTimeLabel(event),
            color: onColor,
          ),
          if (event.location != null) ...[
            const SizedBox(height: 4),
            IconLine(
              icon: Icons.place_outlined,
              text: event.location!,
              color: onColor,
            ),
          ],
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: AppRadii.cardRadius,
          boxShadow: AppShadows.soft,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.accent),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: AppTextStyles.title)),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AppTextStyles.bodySecondary);
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTextStyles.bodySecondary)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTextStyles.body.copyWith(
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Done tasks grouped by assignee; attendees without any are listed last.
class _WhoBroughtWhat extends ConsumerWidget {
  const _WhoBroughtWhat({required this.tasks, required this.attending});

  final List<Task> tasks;
  final List<String> attending;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (tasks.isEmpty) return const _Empty(SummaryStrings.noTasks);
    final brought = <String, List<String>>{};
    for (final task in tasks) {
      final assignee = task.assigneeId;
      if (task.done && assignee != null) {
        brought.putIfAbsent(assignee, () => []).add(task.title);
      }
    }
    final withItems = brought.keys.toList()
      ..sort((a, b) {
        final byCount = brought[b]!.length.compareTo(brought[a]!.length);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    final without = [
      for (final id in attending)
        if (!brought.containsKey(id)) id,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final id in [...withItems, ...without])
          Padding(
            key: ValueKey('brought-$id'),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MemberAvatar(id, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ref.watch(profileProvider(id)).value?.firstName ?? '',
                        style: AppTextStyles.body.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        brought[id]?.join(', ') ??
                            SummaryStrings.broughtNothing,
                        style: AppTextStyles.bodySecondary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
