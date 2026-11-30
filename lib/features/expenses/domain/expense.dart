import '../../../core/money.dart';

enum SplitType { equal, custom }

class Expense {
  const Expense({
    required this.id,
    required this.eventId,
    required this.title,
    required this.amount,
    required this.payerId,
    required this.splitType,
    required this.createdBy,
    required this.createdAt,
    this.note,
  });

  final String id;
  final String eventId;
  final String title;
  final Money amount;
  final String payerId;
  final SplitType splitType;
  final String createdBy;
  final DateTime createdAt;
  final String? note;

  @override
  bool operator ==(Object other) =>
      other is Expense &&
      other.id == id &&
      other.eventId == eventId &&
      other.title == title &&
      other.amount == amount &&
      other.payerId == payerId &&
      other.splitType == splitType &&
      other.createdBy == createdBy &&
      other.createdAt == createdAt &&
      other.note == note;

  @override
  int get hashCode => Object.hash(
    id,
    eventId,
    title,
    amount,
    payerId,
    splitType,
    createdBy,
    createdAt,
    note,
  );

  @override
  String toString() => 'Expense($id, $title, ${amount.kurus})';
}

class ExpenseShare {
  const ExpenseShare({
    required this.expenseId,
    required this.userId,
    required this.amount,
  });

  final String expenseId;
  final String userId;
  final Money amount;

  @override
  bool operator ==(Object other) =>
      other is ExpenseShare &&
      other.expenseId == expenseId &&
      other.userId == userId &&
      other.amount == amount;

  @override
  int get hashCode => Object.hash(expenseId, userId, amount);

  @override
  String toString() => 'ExpenseShare($userId, ${amount.kurus})';
}

class ExpenseWithShares {
  const ExpenseWithShares(this.expense, this.shares);

  final Expense expense;

  final List<ExpenseShare> shares;
}

class Settlement {
  const Settlement({
    required this.id,
    required this.eventId,
    required this.fromUserId,
    required this.toUserId,
    required this.amount,
    required this.createdBy,
    required this.createdAt,
  });

  final String id;
  final String eventId;
  final String fromUserId;
  final String toUserId;
  final Money amount;
  final String createdBy;
  final DateTime createdAt;

  @override
  bool operator ==(Object other) =>
      other is Settlement &&
      other.id == id &&
      other.eventId == eventId &&
      other.fromUserId == fromUserId &&
      other.toUserId == toUserId &&
      other.amount == amount &&
      other.createdBy == createdBy &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(
    id,
    eventId,
    fromUserId,
    toUserId,
    amount,
    createdBy,
    createdAt,
  );

  @override
  String toString() => 'Settlement($fromUserId → $toUserId, ${amount.kurus})';
}
