import 'dart:math';

import 'event_failure.dart';

enum InviteCodeError { empty, invalidCharacters, wrongLength }

/// Invite codes: [length] characters from [alphabet], which leaves out the
/// look-alikes 0 O 1 I L. Case-insensitive.
abstract final class InviteCode {
  static const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const length = 6;

  static String generate(Random random) => String.fromCharCodes(
    List.generate(
      length,
      (_) => alphabet.codeUnitAt(random.nextInt(alphabet.length)),
    ),
  );

  /// Generates codes until [isTaken] returns false.
  static String generateUnique(
    Random random,
    bool Function(String code) isTaken, {
    int maxAttempts = 20,
  }) {
    for (var i = 0; i < maxAttempts; i++) {
      final code = generate(random);
      if (!isTaken(code)) return code;
    }
    throw StateError('No free invite code after $maxAttempts attempts');
  }

  /// Turns user input into a code: removes whitespace and uppercases ASCII
  /// letters. Throws [InvalidInviteCode] if the result is not a valid code.
  static String normalize(String input) {
    final buffer = StringBuffer();
    for (final unit in input.codeUnits) {
      if (_isWhitespace(unit)) continue;
      // ASCII only: never touch Turkish letters (ı, i, ş...) with
      // toUpperCase; they are simply invalid here.
      final isLowerAscii = unit >= 0x61 && unit <= 0x7A;
      buffer.writeCharCode(isLowerAscii ? unit - 0x20 : unit);
    }
    final code = buffer.toString();
    if (code.isEmpty) throw const InvalidInviteCode(InviteCodeError.empty);
    if (code.split('').any((c) => !alphabet.contains(c))) {
      throw const InvalidInviteCode(InviteCodeError.invalidCharacters);
    }
    if (code.length != length) {
      throw const InvalidInviteCode(InviteCodeError.wrongLength);
    }
    return code;
  }

  static bool isValid(String code) {
    try {
      return normalize(code) == code;
    } on InvalidInviteCode {
      return false;
    }
  }

  static bool _isWhitespace(int unit) =>
      unit == 0x20 || (unit >= 0x09 && unit <= 0x0D) || unit == 0xA0;
}
