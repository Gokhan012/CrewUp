import '../../../core/money.dart';
import 'expense.dart';
import 'settle_up.dart';

enum ExpenseFieldError {
  titleRequired,
  titleTooShort,
  titleTooLong,
  amountNotPositive,
  amountTooLarge,
  noParticipants,
  payerNotMember,
  participantNotMember,
  shareNegative,
  sharesDontSum,
  noteTooLong,
}

/// User input for adding or editing an expense.
class ExpenseDraft {
  /// [participantIds] share an equal split; with [SplitType.custom] each of
  /// them needs an entry in [customShares].
  ExpenseDraft({
    required String title,
    required this.amount,
    required this.payerId,
    required this.splitType,
    required Iterable<String> participantIds,
    this.customShares = const {},
    String? note,
  }) : title = title.trim(),
       participantIds = (participantIds.toSet().toList()..sort()),
       note = (note?.trim().isEmpty ?? true) ? null : note!.trim();

  static const titleMin = 2;
  static const titleMax = 60;
  static const noteMax = 200;
  static const maxAmount = Money.lira(1000000);

  final String title;
  final Money amount;
  final String payerId;
  final SplitType splitType;

  /// Sorted by user id, without duplicates.
  final List<String> participantIds;
  final Map<String, Money> customShares;
  final String? note;

  /// Shares per participant, sorted by user id. Only valid when [validate]
  /// returns no errors.
  Map<String, Money> shares() => switch (splitType) {
    SplitType.equal => equalSplit(amount, participantIds),
    SplitType.custom => {
      for (final id in participantIds) id: customShares[id] ?? Money.zero,
    },
  };

  List<ExpenseFieldError> validate({required Set<String> memberIds}) {
    final errors = <ExpenseFieldError>[?validateTitle(title)];
    final amountError = validateAmount(amount);
    if (amountError != null) errors.add(amountError);
    if (!memberIds.contains(payerId)) {
      errors.add(ExpenseFieldError.payerNotMember);
    }
    if (participantIds.isEmpty) {
      errors.add(ExpenseFieldError.noParticipants);
    } else if (participantIds.any((id) => !memberIds.contains(id))) {
      errors.add(ExpenseFieldError.participantNotMember);
    }
    if (splitType == SplitType.custom && participantIds.isNotEmpty) {
      final shares = _customAmounts;
      if (shares.any((m) => m.isNegative)) {
        errors.add(ExpenseFieldError.shareNegative);
      } else if (shares.fold(Money.zero, (a, b) => a + b) != amount) {
        errors.add(ExpenseFieldError.sharesDontSum);
      }
    }
    if ((note ?? '').runes.length > noteMax) {
      errors.add(ExpenseFieldError.noteTooLong);
    }
    return errors;
  }

  List<Money> get _customAmounts => [
    for (final id in participantIds) customShares[id] ?? Money.zero,
  ];

  // Lengths are counted in code points, like Postgres char_length().
  static ExpenseFieldError? validateTitle(String? value) {
    final length = (value ?? '').trim().runes.length;
    if (length == 0) return ExpenseFieldError.titleRequired;
    if (length < titleMin) return ExpenseFieldError.titleTooShort;
    if (length > titleMax) return ExpenseFieldError.titleTooLong;
    return null;
  }

  static ExpenseFieldError? validateAmount(Money amount) {
    if (amount.kurus <= 0) return ExpenseFieldError.amountNotPositive;
    if (amount > maxAmount) return ExpenseFieldError.amountTooLarge;
    return null;
  }
}
