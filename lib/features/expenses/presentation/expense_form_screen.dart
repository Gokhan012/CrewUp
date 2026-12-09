import '../../../core/widgets/form_label.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/loading_scaffold.dart';
import '../../../core/widgets/message_scaffold.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/money.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/snack.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event_member.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/events_strings.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../data/receipt_scanner.dart';
import '../domain/expense.dart';
import '../domain/expense_draft.dart';
import '../domain/receipt_scan.dart';
import '../domain/settle_up.dart';
import 'expense_sheets.dart';
import 'expenses_providers.dart';
import 'expenses_strings.dart';

class ExpenseFormScreen extends ConsumerWidget {
  const ExpenseFormScreen({super.key, required this.eventId, this.expenseId});

  final String eventId;
  final String? expenseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    final membersValue = ref.watch(eventMembersProvider(eventId));
    final expensesValue = ref.watch(expensesProvider(eventId));
    final title = expenseId == null
        ? ExpensesStrings.addExpense
        : ExpensesStrings.editExpense;
    if ([membersValue, expensesValue].any((v) => v.hasError && !v.hasValue)) {
      return MessageScaffold(
        title: title,
        icon: Icons.error_outline_rounded,
        message: EventsStrings.loadError,
        onRetry: () {
          ref.invalidate(eventMembersProvider(eventId));
          ref.invalidate(expensesProvider(eventId));
        },
      );
    }
    final members = membersValue.value;
    final expenses = expensesValue.value;
    if (members == null || expenses == null || userId == null) {
      return LoadingScaffold(title: title);
    }
    final initial = expenseId == null
        ? null
        : expenses.where((e) => e.expense.id == expenseId).firstOrNull;
    if (!members.any((m) => m.userId == userId) ||
        (expenseId != null && initial == null)) {
      return MessageScaffold(
        title: title,
        icon: Icons.event_busy_outlined,
        heading: EventsStrings.notFound,
        message: EventsStrings.notFoundBody,
      );
    }
    return _ExpenseForm(
      eventId: eventId,
      members: members,
      userId: userId,
      initial: initial,
    );
  }
}

class _ExpenseForm extends ConsumerStatefulWidget {
  const _ExpenseForm({
    required this.eventId,
    required this.members,
    required this.userId,
    required this.initial,
  });

  final String eventId;
  final List<EventMember> members;
  final String userId;
  final ExpenseWithShares? initial;

  @override
  ConsumerState<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends ConsumerState<_ExpenseForm> {
  late final _title = TextEditingController(
    text: widget.initial?.expense.title,
  );
  late final _amount = TextEditingController(
    text: widget.initial?.expense.amount.toInput(),
  );
  late final _note = TextEditingController(text: widget.initial?.expense.note);
  late String _payerId = widget.initial?.expense.payerId ?? widget.userId;
  late SplitType _split = widget.initial?.expense.splitType ?? SplitType.equal;

  late final Set<String> _participants = widget.initial != null
      ? {for (final s in widget.initial!.shares) s.userId}
      : {
          for (final m in widget.members)
            if (m.rsvp == Rsvp.yes || m.rsvp == Rsvp.maybe) m.userId,
          _payerId,
        };

  late final Map<String, TextEditingController> _custom = {
    for (final m in widget.members)
      m.userId: TextEditingController(
        text: widget.initial?.expense.splitType == SplitType.custom
            ? widget.initial!.shares
                  .where((s) => s.userId == m.userId)
                  .firstOrNull
                  ?.amount
                  .toInput()
            : null,
      ),
  };
  bool _saving = false;
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_title, _amount, _note, ..._custom.values]) {
      c.addListener(_changed);
    }
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    for (final c in [_title, _amount, _note, ..._custom.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Set<String> get _memberIds => {for (final m in widget.members) m.userId};

  Money? get _amountValue => Money.tryParse(_amount.text);

  Map<String, Money>? get _customShares {
    final shares = <String, Money>{};
    for (final id in _participants) {
      final text = _custom[id]!.text.trim();
      final value = text.isEmpty ? Money.zero : Money.tryParse(text);
      if (value == null) return null;
      shares[id] = value;
    }
    return shares;
  }

  ExpenseDraft? get _draft {
    final amount = _amountValue;
    final custom = _split == SplitType.custom ? _customShares : const {};
    if (amount == null || custom == null) return null;
    return ExpenseDraft(
      title: _title.text,
      amount: amount,
      payerId: _payerId,
      splitType: _split,
      participantIds: _participants,
      customShares: custom.cast<String, Money>(),
      note: _note.text,
    );
  }

  List<ExpenseFieldError> get _errors =>
      _draft?.validate(memberIds: _memberIds) ?? const [];

  bool get _canSave => _draft != null && _errors.isEmpty && !_saving;

  Money? get _remaining {
    final amount = _amountValue;
    if (amount == null) return null;
    var sum = Money.zero;
    for (final id in _participants) {
      sum += Money.tryParse(_custom[id]!.text) ?? Money.zero;
    }
    return amount - sum;
  }

  void _distribute() {
    final amount = _amountValue;
    if (amount == null || _participants.isEmpty) return;
    final shares = equalSplit(amount, _participants);
    for (final e in _custom.entries) {
      e.value.text = shares[e.key]?.toInput() ?? '';
    }
  }

  Future<void> _save() async {
    final draft = _draft;
    if (!_canSave || draft == null) return;
    setState(() => _saving = true);
    final repository = ref.read(expenseRepositoryProvider);
    try {
      final initial = widget.initial;
      if (initial == null) {
        await repository.addExpense(
          widget.eventId,
          draft,
          userId: widget.userId,
        );
      } else {
        await repository.updateExpense(
          initial.expense.id,
          draft,
          userId: widget.userId,
        );
      }
      if (mounted) context.pop();
    } catch (error) {
      if (mounted) showExpenseError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _scanReceipt(ReceiptScanner scanner) async {
    final source = await showAppSheet<ReceiptSource>(
      context: context,
      builder: (_) => const _ReceiptSourceSheet(),
    );
    if (source == null || !mounted) return;
    setState(() => _scanning = true);
    try {
      final scan = await scanner.scan(source);
      if (scan != null && mounted) _applyScan(scan);
    } catch (error, stack) {
      AppLogger.error('EXPENSES', 'expense.scanReceipt', error, stack);
      if (mounted) {
        showMessage(
          context,
          ExpensesStrings.scanError(switch (error) {
            ReceiptScanException(:final error) => error,
            _ => ReceiptScanError.failed,
          }),
        );
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  String? _scannedTitle;

  void _applyScan(ReceiptScan scan) {
    final merchant = scan.merchant;
    final title = _title.text.trim();
    if (title.isEmpty || title == _scannedTitle) {
      _title.text = merchant ?? '';
      _scannedTitle = merchant;
    }
    final total = scan.total;
    if (total != null) _amount.text = total.toInput();
    showMessage(
      context,
      total != null
          ? ExpensesStrings.scanFilled(total)
          : merchant != null
          ? ExpensesStrings.scanNoTotal
          : ExpensesStrings.scanNothing,
    );
  }

  String? get _listError {
    for (final error in _errors) {
      switch (error) {
        case ExpenseFieldError.noParticipants ||
            ExpenseFieldError.participantNotMember ||
            ExpenseFieldError.shareNegative ||
            ExpenseFieldError.sharesDontSum:
          return ExpensesStrings.fieldError(error);
        default:
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final amount = _amountValue;
    final equalShares =
        _split == SplitType.equal && amount != null && _participants.isNotEmpty
        ? equalSplit(amount, _participants)
        : const <String, Money>{};
    final remaining = _remaining;
    final scanner = widget.initial == null
        ? ref.watch(receiptScannerProvider)
        : null;
    String name(String id) =>
        ref.watch(profileProvider(id)).value?.firstName ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initial == null
              ? ExpensesStrings.addExpense
              : ExpensesStrings.editExpense,
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (scanner != null) ...[
                OutlinedButton.icon(
                  key: const Key('scan-receipt'),
                  onPressed: _scanning || _saving
                      ? null
                      : () => _scanReceipt(scanner),
                  icon: _scanning
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.document_scanner_outlined),
                  label: Text(
                    _scanning
                        ? ExpensesStrings.scanning
                        : ExpensesStrings.scanReceipt,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                decoration: const InputDecoration(
                  hintText: ExpensesStrings.titleHint,
                  prefixIcon: Icon(Icons.receipt_long_outlined),
                ),
                validator: (v) {
                  final error = ExpenseDraft.validateTitle(v);
                  return error == null
                      ? null
                      : ExpensesStrings.fieldError(error);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                autovalidateMode: AutovalidateMode.onUserInteraction,
                decoration: const InputDecoration(
                  hintText: ExpensesStrings.amountHint,
                  prefixIcon: Icon(Icons.payments_outlined),
                  suffixText: '₺',
                ),
                validator: (v) {
                  final value = Money.tryParse(v ?? '');
                  if (value == null) return ExpensesStrings.amountInvalid;
                  final error = ExpenseDraft.validateAmount(value);
                  return error == null
                      ? null
                      : ExpensesStrings.fieldError(error);
                },
              ),
              const FormLabel(ExpensesStrings.payer),
              DropdownButtonFormField<String>(
                initialValue: _payerId,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                items: [
                  for (final m in widget.members)
                    DropdownMenuItem(
                      value: m.userId,
                      child: Text(name(m.userId)),
                    ),
                ],
                onChanged: (id) => setState(() => _payerId = id ?? _payerId),
              ),
              const FormLabel(ExpensesStrings.split),
              SegmentedButton<SplitType>(
                segments: const [
                  ButtonSegment(
                    value: SplitType.equal,
                    label: Text(ExpensesStrings.equal),
                  ),
                  ButtonSegment(
                    value: SplitType.custom,
                    label: Text(ExpensesStrings.custom),
                  ),
                ],
                selected: {_split},
                onSelectionChanged: (s) => setState(() => _split = s.first),
              ),
              const FormLabel(ExpensesStrings.participants),
              if (_split == SplitType.custom)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        remaining == null
                            ? ''
                            : ExpensesStrings.remaining(remaining),
                        key: const Key('expense-remaining'),
                        style: AppTextStyles.body.copyWith(
                          fontWeight: FontWeight.w700,
                          color: remaining == null
                              ? AppColors.textSecondary
                              : remaining.isZero
                              ? AppColors.tileGreen
                              : remaining.isNegative
                              ? AppColors.error
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: amount == null ? null : _distribute,
                      icon: const Icon(Icons.balance_rounded),
                      label: const Text(ExpensesStrings.distribute),
                    ),
                  ],
                ),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: AppRadii.cardRadius,
                  boxShadow: AppShadows.soft,
                ),
                child: Column(
                  children: [
                    for (final m in widget.members)
                      _ParticipantRow(
                        key: ValueKey('participant-${m.userId}'),
                        userId: m.userId,
                        name: name(m.userId),
                        selected: _participants.contains(m.userId),
                        onSelected: (v) => setState(
                          () => v
                              ? _participants.add(m.userId)
                              : _participants.remove(m.userId),
                        ),
                        trailing: _split == SplitType.equal
                            ? Text(
                                equalShares[m.userId] == null
                                    ? ''
                                    : ExpensesStrings.money(
                                        equalShares[m.userId]!,
                                      ),
                                style: AppTextStyles.body.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              )
                            : SizedBox(
                                width: 110,
                                child: TextField(
                                  key: Key('share-${m.userId}'),
                                  controller: _custom[m.userId],
                                  enabled: _participants.contains(m.userId),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  textAlign: TextAlign.end,
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    hintText: '0',
                                    suffixText: '₺',
                                  ),
                                ),
                              ),
                      ),
                  ],
                ),
              ),
              if (_listError case final error?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Text(
                    error,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              TextField(
                controller: _note,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: ExpensesStrings.noteHint,
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 24),
              GradientButton(
                label: widget.initial == null
                    ? ExpensesStrings.add
                    : ExpensesStrings.save,
                isLoading: _saving,
                showArrow: false,
                onPressed: _canSave ? _save : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReceiptSourceSheet extends StatelessWidget {
  const _ReceiptSourceSheet();

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String label, ReceiptSource source) => ListTile(
      leading: Icon(icon),
      title: Text(label),
      onTap: () => Navigator.pop(context, source),
    );
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          tile(
            Icons.photo_camera_outlined,
            ExpensesStrings.fromCamera,
            ReceiptSource.camera,
          ),
          tile(
            Icons.photo_library_outlined,
            ExpensesStrings.fromGallery,
            ReceiptSource.gallery,
          ),
        ],
      ),
    );
  }
}

class _ParticipantRow extends StatelessWidget {
  const _ParticipantRow({
    super.key,
    required this.userId,
    required this.name,
    required this.selected,
    required this.onSelected,
    required this.trailing,
  });

  final String userId;
  final String name;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
      child: Row(
        children: [
          Checkbox(value: selected, onChanged: (v) => onSelected(v ?? false)),
          MemberAvatar(userId, size: 30),
          const SizedBox(width: 10),
          Expanded(child: Text(name, style: AppTextStyles.body)),
          trailing,
        ],
      ),
    );
  }
}
