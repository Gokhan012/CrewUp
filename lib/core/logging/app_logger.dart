import 'dart:collection';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import '../domain_failure.dart';
import 'redact.dart';
import 'supabase_error_describer.dart';

abstract final class AppLogger {
  static const capacity = 200;

  @visibleForTesting
  static bool releaseMode = kReleaseMode;

  static final _recent = ListQueue<String>();
  static String? _lastErrorSummary;
  static DateTime? _lastRawErrorAt;

  static const pairWindow = Duration(seconds: 2);

  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  static List<String> get recent => List.unmodifiable(_recent);

  static String? get lastErrorSummary => _lastErrorSummary;

  static void info(String tag, String message) =>
      _emit(tag, 'INFO', message, const []);

  static void warn(String tag, String message) =>
      _emit(tag, 'WARN', message, const []);

  static void error(
    String tag,
    String operation,
    Object error, [
    StackTrace? stack,
  ]) {
    final description = describeError(error, stack);
    if (releaseMode) {
      _emit(tag, 'ERROR', 'op=$operation type=${description.type}', const []);
      return;
    }
    final at = now();
    if (error is DomainFailure) {
      final raw = _lastRawErrorAt;
      if (raw == null || at.difference(raw) > pairWindow) {
        _lastErrorSummary = redact(description.summary);
      }
    } else {
      _lastErrorSummary = redact(description.summary);
      _lastRawErrorAt = at;
    }
    _emit(
      tag,
      error is DomainFailure ? 'WARN' : 'ERROR',
      'op=$operation ${description.summary}',
      description.stackFrames,
    );
  }

  @visibleForTesting
  static void clear() {
    _recent.clear();
    _lastErrorSummary = null;
    _lastRawErrorAt = null;
    now = DateTime.now;
  }

  static void _emit(
    String tag,
    String level,
    String message,
    List<String> extraLines,
  ) {
    if (releaseMode && level != 'ERROR') return;
    final prefix = '[EO][$tag][$level]';
    final time = DateTime.now().toIso8601String();
    final lines = [
      redact('$prefix $time $message'),
      for (final line in extraLines) redact('$prefix   $line'),
    ];
    for (final line in lines) {
      _recent.addLast(line);
      if (_recent.length > capacity) _recent.removeFirst();
    }
    final block = lines.join('\n');
    debugPrint(block);
    developer.log(block, name: 'EO');
  }
}
