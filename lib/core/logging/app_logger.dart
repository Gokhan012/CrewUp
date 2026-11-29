import 'dart:collection';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import '../domain_failure.dart';
import 'redact.dart';
import 'supabase_error_describer.dart';

/// Development diagnostics. Every line starts with `[EO][TAG][LEVEL]` so
/// the `flutter run` terminal can be filtered, is passed through [redact],
/// and is kept in [recent]. Never pass request bodies, passwords, tokens or
/// keys. Release builds emit only error lines without details or stack.
abstract final class AppLogger {
  static const capacity = 200;

  /// Overridable in tests only.
  @visibleForTesting
  static bool releaseMode = kReleaseMode;

  static final _recent = ListQueue<String>();
  static String? _lastErrorSummary;
  static DateTime? _lastRawErrorAt;

  /// A [DomainFailure] logged this soon after a raw error is taken as that
  /// error, mapped, and keeps the raw error's [lastErrorSummary].
  static const pairWindow = Duration(seconds: 2);

  /// Overridable in tests only.
  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  /// The last [capacity] lines, oldest first, already redacted.
  static List<String> get recent => List.unmodifiable(_recent);

  /// Short redacted description of the last error (debug UI only). A raw
  /// exception always sets it; an already-mapped [DomainFailure] only when
  /// no raw error was logged within [pairWindow] before it, so the hint keeps
  /// showing the root cause instead of e.g. `UnknownEventFailure`.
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
      // A mapped failure repeats a raw error (or is an expected one).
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
