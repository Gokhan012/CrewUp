import '../../../core/turkish_text.dart';
import '../../events/domain/invite_code.dart';

/// A personal list of friends (e.g. "Piknik ekibi") to pick them at once.
/// Only the owner sees it. Maps to a future `friend_groups` table with a
/// `friend_group_members` join table (step 7e).
class FriendGroup {
  const FriendGroup({
    required this.id,
    required this.ownerId,
    required this.name,
    this.memberIds = const [],
  });

  static const nameMax = 30;
  static const maxMembers = 20;

  /// Groups one user may have.
  static const maxGroups = 10;

  final String id;
  final String ownerId;
  final String name;

  /// Accepted friends of the owner, in the order they were added.
  final List<String> memberIds;

  FriendGroup copyWith({String? name, List<String>? memberIds}) => FriendGroup(
    id: id,
    ownerId: ownerId,
    name: name ?? this.name,
    memberIds: memberIds ?? this.memberIds,
  );

  /// The trimmed name if it has 1-30 characters (code points), else null.
  static String? validName(String name) {
    final trimmed = name.trim();
    final length = trimmed.runes.length;
    return length >= 1 && length <= nameMax ? trimmed : null;
  }
}

/// [groups] by name, Turkish order.
List<FriendGroup> sortGroups(Iterable<FriendGroup> groups) =>
    [...groups]..sort((a, b) => compareTurkish(a.name, b.name));

/// Personal friend codes: [length] characters from the invite-code
/// alphabet (no look-alikes such as 0/O, 1/I/L), so they are easy to read
/// out and type.
abstract final class FriendCode {
  static const length = 8;
  static const alphabet = InviteCode.alphabet;

  /// The code of [userId]: deterministic (the same every time), so the fake
  /// needs no storage. Step 7e stores a random unique code per profile.
  static String forUser(String userId) {
    // Two FNV-1a hashes give 64 bits, plenty for 8 characters of 31.
    var value = (_fnv(userId) << 32) ^ _fnv('$userId#friend-code');
    value &= 0x7FFFFFFFFFFFFFFF;
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(alphabet[value % alphabet.length]);
      value ~/= alphabet.length;
    }
    return buffer.toString();
  }

  static int _fnv(String input) {
    var hash = 0x811C9DC5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash;
  }

  /// User input as a code: spaces and dashes removed, ASCII letters
  /// uppercased (Turkish letters are never touched: they are just
  /// invalid). Null when the result is not a valid code.
  static String? normalize(String input) {
    final buffer = StringBuffer();
    for (final unit in input.codeUnits) {
      if (unit == 0x20 || unit == 0x2D || unit == 0x09) continue;
      final isLowerAscii = unit >= 0x61 && unit <= 0x7A;
      buffer.writeCharCode(isLowerAscii ? unit - 0x20 : unit);
    }
    final code = buffer.toString();
    if (code.length != length) return null;
    if (code.split('').any((c) => !alphabet.contains(c))) return null;
    return code;
  }

  /// "ABCD EFGH": easier to read aloud.
  static String display(String code) => code.length == length
      ? '${code.substring(0, 4)} ${code.substring(4)}'
      : code;
}
