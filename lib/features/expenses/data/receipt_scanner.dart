import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/money.dart';
import '../domain/expense_draft.dart';
import '../domain/receipt_scan.dart';

enum ReceiptSource { camera, gallery }

abstract interface class ReceiptScanner {
  Future<ReceiptScan?> scan(ReceiptSource source);
}

typedef ReceiptImagePicker = Future<String?> Function(ReceiptSource source);

class CloudReceiptScanner implements ReceiptScanner {
  CloudReceiptScanner(this._client, {ReceiptImagePicker? pick})
    : _pick = pick ?? _pickWithImagePicker;

  final SupabaseClient _client;
  final ReceiptImagePicker _pick;

  static const functionName = 'scan-receipt';
  static const timeout = Duration(seconds: 40);

  @override
  Future<ReceiptScan?> scan(ReceiptSource source) async {
    final path = await _pick(source);
    if (path == null) return null;
    final bytes = await File(path).readAsBytes();
    try {
      final response = await _client.functions
          .invoke(
            functionName,
            body: {'image': base64Encode(bytes), 'mime_type': _mimeType(path)},
          )
          .timeout(timeout);
      return parse(response.data);
    } catch (error, stack) {
      Error.throwWithStackTrace(ReceiptScanException(errorOf(error)), stack);
    }
  }

  static ReceiptScanError errorOf(Object error) => switch (error) {
    FunctionException(status: 429) => ReceiptScanError.quota,
    FunctionException(status: 503) ||
    TimeoutException() => ReceiptScanError.busy,
    FunctionException() || FormatException() => ReceiptScanError.failed,
    _ => ReceiptScanError.network,
  };

  static String _mimeType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  static ReceiptScan parse(Object? data) {
    if (data is! Map) throw const FormatException('receipt response');
    final merchantText = data['merchant'];
    final merchant = merchantText is String ? merchantText.trim() : '';
    final kurus = data['total_kurus'];
    final total = kurus is int ? Money(kurus) : null;
    return ReceiptScan(
      merchant:
          merchant.runes.length >= ExpenseDraft.titleMin &&
              merchant.runes.length <= ExpenseDraft.titleMax
          ? merchant
          : null,
      total:
          total != null &&
              !total.isNegative &&
              !total.isZero &&
              total <= ExpenseDraft.maxAmount
          ? total
          : null,
    );
  }

  static final _picker = ImagePicker();

  static Future<String?> _pickWithImagePicker(ReceiptSource source) async {
    final file = await _picker.pickImage(
      source: switch (source) {
        ReceiptSource.camera => ImageSource.camera,
        ReceiptSource.gallery => ImageSource.gallery,
      },
      maxWidth: 2000,
      imageQuality: 90,
    );
    return file?.path;
  }
}
