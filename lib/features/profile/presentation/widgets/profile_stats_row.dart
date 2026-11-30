import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/capabilities.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/async_value_view.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../events/presentation/events_providers.dart';
import '../../domain/profile_stats.dart';
import '../profile_providers.dart';
import '../profile_strings.dart';

/// The stat cards: in one row when each gets enough room, else two per
/// row.
class ProfileStatsRow extends ConsumerWidget {
  const ProfileStatsRow({super.key});

  void _open(BuildContext context, WidgetRef ref, ProfileStat stat) {
    void events(EventsFilter filter) {
      ref.read(eventsFilterProvider.notifier).show(filter);
      context.go(AppRoutes.events);
    }

    switch (stat) {
      case ProfileStat.events:
        events(EventsFilter.all);
      case ProfileStat.owned:
        events(EventsFilter.owned);
      case ProfileStat.doneTasks:
        context.push(AppRoutes.profileTasks);
      case ProfileStat.friends:
        context.go(AppRoutes.friends);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = visibleProfileStats(ref.watch(capabilitiesProvider));
    return AsyncValueView(
      value: ref.watch(profileStatsProvider),
      errorMessage: ProfileStrings.loadError,
      errorPadding: EdgeInsets.zero,
      onRetry: () => retryProfileStats(ref),
      loading: Skeleton(
        child: _StatGrid(
          cards: [
            for (final _ in visible)
              const AppCard(
                padding: _StatCard.padding,
                child: SkeletonBox(height: 48),
              ),
          ],
        ),
      ),
      data: (counts) => _StatGrid(
        cards: [
          for (final MapEntry(key: stat, value: count) in counts.entries)
            _StatCard(
              key: ValueKey('profile-stat-${stat.name}'),
              stat: stat,
              count: count,
              onTap: () => _open(context, ref, stat),
            ),
        ],
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.cards});

  /// In unscaled text units: fits the longest word of the labels.
  static const _minCardWidth = 100.0;
  static const _gap = AppSpacing.sm;

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final n = cards.length;
        final needed = n * _minCardWidth * scale + (n - 1) * _gap;
        final columns = constraints.maxWidth >= needed ? n : 2;
        return Column(
          children: [
            for (var i = 0; i < n; i += columns) ...[
              if (i > 0) const SizedBox(height: _gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = i; j < i + columns && j < n; j++) ...[
                      if (j > i) const SizedBox(width: _gap),
                      Expanded(child: cards[j]),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    super.key,
    required this.stat,
    required this.count,
    required this.onTap,
  });

  static const padding = EdgeInsets.symmetric(
    horizontal: AppSpacing.sm,
    vertical: AppSpacing.md,
  );

  final ProfileStat stat;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: ProfileStrings.statLabel(stat, count),
      excludeSemantics: true,
      onTap: onTap,
      child: AppCard(
        onTap: onTap,
        padding: padding,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$count',
              style: AppTextStyles.headline.copyWith(
                color: AppColors.primaryBlue,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              ProfileStrings.stat(stat),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.label.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
