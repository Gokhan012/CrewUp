import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/money.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../../expenses/domain/settle_up.dart';
import '../../expenses/presentation/expenses_providers.dart';
import '../domain/my_balances.dart';
import 'highlight_page.dart';
import 'highlights_providers.dart';
import 'highlights_strings.dart';

/// "Hesaplarım": my balance in each event and the simplified payments
/// that involve me; a payment opens the event's "Ödemeler" tab.
class MyBalancesScreen extends ConsumerWidget {
  const MyBalancesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return HighlightPage<MyBalances>(
      title: HighlightsStrings.balancesTitle,
      value: ref.watch(myBalancesProvider),
      onRetry: () {
        ref.invalidate(myEventsProvider);
        ref.invalidate(eventMembersProvider);
        ref.invalidate(expensesProvider);
        ref.invalidate(settlementsProvider);
      },
      children: (all) => [
        _Totals(all),
        const SizedBox(height: AppSpacing.xl),
        if (all.events.isEmpty)
          const EmptyState(
            icon: Icons.celebration_outlined,
            message: HighlightsStrings.allSettled,
          ),
        for (final e in all.events) ...[
          AppCard(
            key: ValueKey('balance-${e.event.id}'),
            onTap: () =>
                context.push(AppRoutes.eventExpenses(e.event.id, tab: 2)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CategoryBadge(category: e.event.category, size: 40),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.event.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.title.copyWith(fontSize: 16),
                          ),
                          Text(
                            HighlightsStrings.balance(e.balance),
                            style: AppTextStyles.label.copyWith(
                              color: _color(e.balance),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.accent,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                if (e.iPay.isNotEmpty)
                  _TransferGroup(
                    title: HighlightsStrings.iPay,
                    transfers: e.iPay,
                  ),
                if (e.paysMe.isNotEmpty)
                  _TransferGroup(
                    title: HighlightsStrings.paysMe,
                    transfers: e.paysMe,
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}

Color _color(Money amount) => amount.isNegative
    ? AppColors.error
    : amount.isZero
    ? AppColors.textSecondary
    : AppColors.tileGreen;

class _Totals extends StatelessWidget {
  const _Totals(this.all);

  final MyBalances all;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, Money amount, Color color) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTextStyles.body)),
          const SizedBox(width: AppSpacing.sm),
          Text(
            HighlightsStrings.money(amount),
            style: AppTextStyles.title.copyWith(color: color),
          ),
        ],
      ),
    );
    return AppCard(
      key: const ValueKey('balance-totals'),
      child: Column(
        children: [
          row(HighlightsStrings.iOwe, all.iOwe, AppColors.error),
          row(HighlightsStrings.owedToMe, all.owedToMe, AppColors.tileGreen),
          const Divider(height: AppSpacing.lg),
          row(HighlightsStrings.net, all.net, _color(all.net)),
        ],
      ),
    );
  }
}

class _TransferGroup extends ConsumerWidget {
  const _TransferGroup({required this.title, required this.transfers});

  final String title;
  final List<Transfer> transfers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider.select((u) => u?.id));
    String name(String id) => id == me
        ? HighlightsStrings.you
        : ref.watch(profileProvider(id)).value?.firstName ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.xs),
        Text(title, style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.sm),
        for (final t in transfers)
          Padding(
            key: ValueKey('my-transfer-${t.fromUserId}-${t.toUserId}'),
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              children: [
                MemberAvatar(
                  t.fromUserId == me ? t.toUserId : t.fromUserId,
                  size: 30,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    HighlightsStrings.transfer(
                      name(t.fromUserId),
                      name(t.toUserId),
                      t.amount,
                    ),
                    style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
