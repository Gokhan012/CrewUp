import '../../../core/widgets/snack.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_sheet.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/formatters.dart';
import '../../../core/money.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../domain/expense.dart';
import '../domain/expense_failure.dart';
import '../domain/settle_up.dart';
import 'expenses_providers.dart';
import 'expenses_strings.dart';

/// Shows an expense error as a snack bar. Never shows raw exception text.
void showExpenseError(BuildContext context, Object error) {
  final failure = error is ExpenseFailure
      ? error
      : UnknownExpenseFailure(error);
  showMessage(context, ExpensesStrings.failure(failure));
}

/// Every share of an expense; edit and delete for its creator.
Future<void> showExpenseDetailSheet(
  BuildContext context, {
  required String eventId,
  required String expenseId,
}) => showAppSheet<void>(
  context: context,
  builder: (_) => _ExpenseDetailSheet(eventId: eventId, expenseId: expenseId),
);

class _ExpenseDetailSheet extends ConsumerWidget {
  const _ExpenseDetailSheet({required this.eventId, required this.expenseId});

  final String eventId;
  final String expenseId;

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Expense expense,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: ExpensesStrings.deleteTitle,
      body: ExpensesStrings.deleteBody(expense.title),
      action: ExpensesStrings.delete,
      cancel: ExpensesStrings.cancel,
    );
    if (!ok || !context.mounted) return;
    final userId = ref.read(currentUserProvider)?.id ?? '';
    try {
      await ref
          .read(expenseRepositoryProvider)
          .deleteExpense(expense.id, userId: userId);
      if (context.mounted) Navigator.pop(context);
    } catch (error) {
      if (context.mounted) showExpenseError(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    final entry = ref
        .watch(expensesProvider(eventId))
        .value
        ?.where((e) => e.expense.id == expenseId)
        .firstOrNull;
    if (entry == null) return const SizedBox(height: 120);
    final e = entry.expense;
    String name(String id) =>
        ref.watch(profileProvider(id)).value?.firstName ?? '';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(e.title, style: AppTextStyles.headline),
            const SizedBox(height: 4),
            Text(
              ExpensesStrings.money(e.amount),
              style: AppTextStyles.display.copyWith(color: AppColors.accent),
            ),
            const SizedBox(height: 6),
            Text(
              '${ExpensesStrings.paidBy(name(e.payerId))} · '
              '${e.splitType == SplitType.equal ? ExpensesStrings.equalAmong(entry.shares.length) : ExpensesStrings.customSplit} · '
              '${formatShortDate(e.createdAt)}',
              style: AppTextStyles.bodySecondary,
            ),
            if (e.note != null) ...[
              const SizedBox(height: 8),
              Text(e.note!, style: AppTextStyles.body),
            ],
            const SizedBox(height: 16),
            const Text(ExpensesStrings.shares, style: AppTextStyles.title),
            for (final share in entry.shares)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: MemberAvatar(share.userId, size: 36),
                title: Text(name(share.userId)),
                trailing: Text(
                  ExpensesStrings.money(share.amount),
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            if (e.createdBy == userId) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        context.push(AppRoutes.editExpense(eventId, e.id));
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text(ExpensesStrings.edit),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                      ),
                      onPressed: () => _delete(context, ref, e),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text(ExpensesStrings.delete),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Records a payment for [transfer]; the amount may be lower (partial),
/// never higher than suggested.
Future<void> showPaymentSheet(
  BuildContext context, {
  required String eventId,
  required Transfer transfer,
  required String fromName,
  required String toName,
}) => showAppSheet<void>(
  context: context,
  builder: (_) => _PaymentSheet(
    eventId: eventId,
    transfer: transfer,
    fromName: fromName,
    toName: toName,
  ),
);

class _PaymentSheet extends ConsumerStatefulWidget {
  const _PaymentSheet({
    required this.eventId,
    required this.transfer,
    required this.fromName,
    required this.toName,
  });

  final String eventId;
  final Transfer transfer;
  final String fromName;
  final String toName;

  @override
  ConsumerState<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<_PaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: widget.transfer.amount.toInput(),
  );
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  String? _validate(String? text) {
    final amount = Money.tryParse(text ?? '');
    if (amount == null) return ExpensesStrings.amountInvalid;
    if (amount.kurus <= 0 || amount > widget.transfer.amount) {
      return ExpensesStrings.paymentTooLarge(widget.transfer.amount);
    }
    return null;
  }

  Future<void> _save() async {
    final userId = ref.read(currentUserProvider)?.id;
    if (_saving || userId == null || !_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(expenseRepositoryProvider)
          .addSettlement(
            widget.eventId,
            fromUserId: widget.transfer.fromUserId,
            toUserId: widget.transfer.toUserId,
            amount: Money.tryParse(_amount.text)!,
            userId: userId,
          );
      if (mounted) Navigator.pop(context);
      messenger.showSnackBar(
        const SnackBar(content: Text(ExpensesStrings.paymentSaved)),
      );
    } catch (error) {
      if (mounted) showExpenseError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                ExpensesStrings.recordPayment,
                style: AppTextStyles.headline,
              ),
              const SizedBox(height: 6),
              Text(
                ExpensesStrings.paymentBody(widget.fromName, widget.toName),
                style: AppTextStyles.bodySecondary,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.payments_outlined),
                  suffixText: '₺',
                ),
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: _validate,
              ),
              const SizedBox(height: 20),
              GradientButton(
                label: ExpensesStrings.save,
                isLoading: _saving,
                showArrow: false,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
