import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_card.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/money.dart';
import '../../auth/presentation/auth_providers.dart';
import 'expenses_providers.dart';
import 'expenses_strings.dart';

/// Color of a balance: green when owed money, red when owing, neutral at 0.
Color balanceColor(Money balance) => balance.isZero
    ? AppColors.textSecondary
    : balance.isNegative
    ? AppColors.error
    : AppColors.tileGreen;

/// "Masraflar" card on the event detail; opens the expenses screen.
class ExpensesSummaryCard extends ConsumerWidget {
  const ExpensesSummaryCard({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    final expenses = ref.watch(expensesProvider(eventId)).value ?? const [];
    final balances = ref.watch(eventBalancesProvider(eventId));
    final total = expenses.fold(Money.zero, (a, e) => a + e.expense.amount);
    final mine = balances?[userId] ?? Money.zero;

    return AppCard(
      onTap: () => context.push(AppRoutes.eventExpenses(eventId)),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(
            Icons.account_balance_wallet_outlined,
            size: 32,
            color: AppColors.accent,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(ExpensesStrings.title, style: AppTextStyles.title),
                const SizedBox(height: 4),
                Text(
                  expenses.isEmpty
                      ? ExpensesStrings.noExpenses
                      : ExpensesStrings.total(total),
                  style: AppTextStyles.bodySecondary,
                ),
                if (expenses.isNotEmpty)
                  Text(
                    ExpensesStrings.myBalance(mine),
                    style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w700,
                      color: balanceColor(mine),
                    ),
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.accent),
        ],
      ),
    );
  }
}
