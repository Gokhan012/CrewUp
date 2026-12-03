import '../../../core/money.dart';

class ReceiptScan {
  const ReceiptScan({this.merchant, this.total});

  final String? merchant;
  final Money? total;

  bool get isEmpty => merchant == null && total == null;
}

enum ReceiptScanError { quota, busy, network, failed }

class ReceiptScanException implements Exception {
  const ReceiptScanException(this.error);

  final ReceiptScanError error;

  @override
  String toString() => 'ReceiptScanException(${error.name})';
}
