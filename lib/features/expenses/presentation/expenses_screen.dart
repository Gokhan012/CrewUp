import '../../../core/widgets/message_scaffold.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_card.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/formatters.dart';
import '../../../core/money.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_scaffold.dart';
import '../../../core/widgets/trailing_row.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/events_strings.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../domain/expense.dart';
import '../domain/settle_up.dart';
import 'expense_sheets.dart';
import 'expenses_providers.dart';
import 'expenses_strings.dart';
import 'expenses_summary_card.dart';

/// First name of a user, '' until the profile is loaded.
String firstNameOf(WidgetRef ref, String userId) =>
    ref.watch(profileProvider(userId)).value?.firstName ?? '';

class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key, required this.eventId, this.initialTab = 0});

  final String eventId;

  /// 0 Harcamalar, 1 Bakiyeler, 2 Ödemeler.
  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    final event = ref.watch(eventProvider(eventId));
    final members = ref.watch(eventMembersProvider(eventId));
    final expenses = ref.watch(expensesProvider(eventId));
    final settlements = ref.watch(settlementsProvider(eventId));
    final balances = ref.watch(eventBalancesProvider(eventId));
    final all = [event, members, expenses, settlements];

    if (all.any((v) => v.hasError)) {
      return MessageScaffold(
        title: ExpensesStrings.title,
        icon: Icons.error_outline_rounded,
        message: EventsStrings.loadError,
        onRetry: () {
          ref.invalidate(eventProvider(eventId));
          ref.invalidate(eventMembersProvider(eventId));
          ref.invalidate(expensesProvider(eventId));
          ref.invalidate(settlementsProvider(eventId));
        },
      );
    }
    if (all.any((v) => !v.hasValue) || balances == null) {
      return const LoadingScaffold(title: ExpensesStrings.title);
    }
    final me = members.requireValue.where((m) => m.userId == userId);
    // Like RLS: only members see the expenses.
    if (event.requireValue == null || me.isEmpty) {
      return const MessageScaffold(
        title: ExpensesStrings.title,
        icon: Icons.event_busy_outlined,
        heading: EventsStrings.notFound,
        message: EventsStrings.notFoundBody,
      );
    }
    final self = me.single;
    final canAdd = self.rsvp != Rsvp.no || self.isOwner;

    return DefaultTabController(
      length: 3,
      initialIndex: initialTab.clamp(0, 2),
      child: Scaffold(
        appBar: AppBar(
          title: const Text(ExpensesStrings.title),
          bottom: TabBar(
            labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            tabs: [
              for (final label in const [
                ExpensesStrings.tabExpenses,
                ExpensesStrings.tabBalances,
                ExpensesStrings.tabPayments,
              ])
                // Shrinks on narrow screens / large text instead of
                // being clipped.
                Tab(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, maxLines: 1),
                  ),
                ),
            ],
          ),
        ),
        floatingActionButton: canAdd
            ? FloatingActionButton.extended(
                onPressed: () => context.push(AppRoutes.newExpense(eventId)),
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                icon: const Icon(Icons.add_rounded),
                label: const Text(ExpensesStrings.addExpense),
              )
            : null,
        body: TabBarView(
          children: [
            _ExpensesTab(
              event: event.requireValue!,
              userId: self.userId,
              expenses: expenses.requireValue,
            ),
            _BalancesTab(userId: self.userId, balances: balances),
            _PaymentsTab(
              eventId: eventId,
              userId: self.userId,
              balances: balances,
              hasExpenses: expenses.requireValue.isNotEmpty,
              settlements: settlements.requireValue,
            ),
          ],
        ),
      ),
    );
  }
}

/// Scrollable tab content; not lazy, so every row stays built.
class _TabBody extends StatelessWidget {
  const _TabBody({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

BoxDecoration _cardDecoration({Color? border}) => BoxDecoration(
  color: AppColors.card,
  borderRadius: AppRadii.cardRadius,
  boxShadow: AppShadows.soft,
  border: border == null ? null : Border.all(color: border, width: 2),
);

class _ExpensesTab extends ConsumerWidget {
  const _ExpensesTab({
    required this.event,
    required this.userId,
    required this.expenses,
  });

  final Event event;
  final String userId;
  final List<ExpenseWithShares> expenses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (expenses.isEmpty) {
      return const _TabBody(
        children: [
          EmptyState(
            icon: Icons.receipt_long_outlined,
            title: ExpensesStrings.noExpenses,
            message: ExpensesStrings.noExpensesHint,
          ),
        ],
      );
    }
    final total = expenses.fold(Money.zero, (a, e) => a + e.expense.amount);
    return _TabBody(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _cardDecoration(),
          child: Text(
            ExpensesStrings.total(total),
            key: const Key('expenses-total'),
            style: AppTextStyles.title,
          ),
        ),
        const SizedBox(height: 12),
        for (final entry in expenses) ...[
          _ExpenseRow(
            key: ValueKey(entry.expense.id),
            entry: entry,
            onTap: () => showExpenseDetailSheet(
              context,
              eventId: event.id,
              expenseId: entry.expense.id,
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _ExpenseRow extends ConsumerWidget {
  const _ExpenseRow({super.key, required this.entry, required this.onTap});

  final ExpenseWithShares entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = entry.expense;
    final split = e.splitType == SplitType.equal
        ? ExpensesStrings.equalAmong(entry.shares.length)
        : ExpensesStrings.customSplit;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          MemberAvatar(e.payerId),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.title,
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  ExpensesStrings.paidBy(firstNameOf(ref, e.payerId)),
                  style: AppTextStyles.bodySecondary,
                ),
                Text(
                  '$split · ${formatShortDate(e.createdAt)}',
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            ExpensesStrings.money(e.amount),
            style: AppTextStyles.title.copyWith(fontSize: 16),
          ),
        ],
      ),
    );
  }
}

class _BalancesTab extends ConsumerWidget {
  const _BalancesTab({required this.userId, required this.balances});

  final String userId;
  final Map<String, Money> balances;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = balances.entries.toList()
      ..sort((a, b) {
        final byAmount = b.value.compareTo(a.value);
        return byAmount != 0 ? byAmount : a.key.compareTo(b.key);
      });
    final largest = rows.fold(0, (m, e) {
      final v = e.value.kurus.abs();
      return v > m ? v : m;
    });

    return _TabBody(
      children: [
        for (final row in rows) ...[
          Container(
            key: ValueKey('balance-${row.key}'),
            padding: const EdgeInsets.all(14),
            decoration: _cardDecoration(
              border: row.key == userId ? AppColors.accent : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    MemberAvatar(row.key, size: 32),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        row.key == userId
                            ? '${firstNameOf(ref, row.key)} (${ExpensesStrings.you})'
                            : firstNameOf(ref, row.key),
                        style: AppTextStyles.body.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      row.value.formatSigned(alwaysCents: true),
                      style: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w700,
                        color: balanceColor(row.value),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _BalanceBar(
                  ratio: largest == 0 ? 0 : row.value.kurus.abs() / largest,
                  negative: row.value.isNegative,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

/// Bar from the center: red to the left for debtors, green to the right
/// for creditors. [ratio] is only a drawing width, not money.
class _BalanceBar extends StatelessWidget {
  const _BalanceBar({required this.ratio, required this.negative});

  final double ratio;
  final bool negative;

  @override
  Widget build(BuildContext context) {
    Widget half({required bool active, required Alignment align}) => Expanded(
      child: Container(
        height: 8,
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: AppRadii.pillRadius,
        ),
        alignment: align,
        child: FractionallySizedBox(
          widthFactor: active ? ratio : 0,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: negative ? AppColors.error : AppColors.tileGreen,
              borderRadius: AppRadii.pillRadius,
            ),
          ),
        ),
      ),
    );
    return Row(
      children: [
        half(active: negative, align: Alignment.centerRight),
        const SizedBox(width: 2),
        half(active: !negative, align: Alignment.centerLeft),
      ],
    );
  }
}

class _PaymentsTab extends ConsumerWidget {
  const _PaymentsTab({
    required this.eventId,
    required this.userId,
    required this.balances,
    required this.hasExpenses,
    required this.settlements,
  });

  final String eventId;
  final String userId;
  final Map<String, Money> balances;
  final bool hasExpenses;
  final List<Settlement> settlements;

  Future<void> _deletePayment(
    BuildContext context,
    WidgetRef ref,
    Settlement s,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: ExpensesStrings.deletePaymentTitle,
      body: ExpensesStrings.deletePaymentBody,
      action: ExpensesStrings.delete,
      cancel: ExpensesStrings.cancel,
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref
          .read(expenseRepositoryProvider)
          .deleteSettlement(s.id, userId: userId);
    } catch (error) {
      if (context.mounted) showExpenseError(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transfers = simplifyDebts(balances);
    return _TabBody(
      children: [
        const Text(ExpensesStrings.suggestions, style: AppTextStyles.title),
        const SizedBox(height: 4),
        const Text(
          ExpensesStrings.suggestionsHint,
          style: AppTextStyles.bodySecondary,
        ),
        const SizedBox(height: 12),
        if (!hasExpenses && settlements.isEmpty)
          const EmptyState(
            icon: Icons.receipt_long_outlined,
            message: ExpensesStrings.noExpenses,
          )
        else if (transfers.isEmpty)
          const EmptyState(
            icon: Icons.celebration_outlined,
            message: ExpensesStrings.allSettled,
          ),
        for (final t in transfers) ...[
          Container(
            key: ValueKey('transfer-${t.fromUserId}-${t.toUserId}'),
            padding: const EdgeInsets.all(14),
            decoration: _cardDecoration(),
            child: Row(
              children: [
                MemberAvatar(t.fromUserId, size: 30),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(Icons.arrow_forward_rounded, size: 18),
                ),
                MemberAvatar(t.toUserId, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: TrailingRow(
                    maxTrailingFraction: 0.4,
                    wrapBelow: 200,
                    main: Text(
                      '${firstNameOf(ref, t.fromUserId)} → '
                      '${firstNameOf(ref, t.toUserId)} · '
                      '${ExpensesStrings.money(t.amount)}',
                      style: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: t.fromUserId == userId || t.toUserId == userId
                        ? FilledButton(
                            onPressed: () => showPaymentSheet(
                              context,
                              eventId: eventId,
                              transfer: t,
                              fromName: firstNameOf(ref, t.fromUserId),
                              toName: firstNameOf(ref, t.toUserId),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.tileGreen,
                              shape: const StadiumBorder(),
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Text(ExpensesStrings.markPaid),
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 16),
        const Text(ExpensesStrings.history, style: AppTextStyles.title),
        const SizedBox(height: 8),
        if (settlements.isEmpty)
          const Text(
            ExpensesStrings.noHistory,
            style: AppTextStyles.bodySecondary,
          ),
        for (final s in settlements)
          Container(
            key: ValueKey(s.id),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
            decoration: _cardDecoration(),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_outline_rounded,
                  color: AppColors.tileGreen,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${firstNameOf(ref, s.fromUserId)} → '
                        '${firstNameOf(ref, s.toUserId)} · '
                        '${ExpensesStrings.money(s.amount)}',
                        style: AppTextStyles.body,
                      ),
                      Text(
                        formatShortDate(s.createdAt),
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (s.createdBy == userId)
                  IconButton(
                    tooltip: ExpensesStrings.deletePayment,
                    icon: const Icon(Icons.delete_outline_rounded),
                    color: AppColors.textSecondary,
                    onPressed: () => _deletePayment(context, ref, s),
                  )
                else
                  const SizedBox(height: 48),
              ],
            ),
          ),
      ],
    );
  }
}
