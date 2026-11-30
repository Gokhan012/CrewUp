import '../../../core/turkish_text.dart';
import '../../events/domain/invite_code.dart';

class FriendGroup {
  const FriendGroup({
    required this.id,
    required this.ownerId,
    required this.name,
    this.memberIds = const [],
  });

  static const nameMax = 30;
  static const maxMembers = 20;

  static const maxGroups = 10;

  final String id;
  final String ownerId;
  final String name;

  final List<String> memberIds;

  FriendGroup copyWith({String? name, List<String>? memberIds}) => FriendGroup(
    id: id,
    ownerId: ownerId,
    name: name ?? this.name,
    memberIds: memberIds ?? this.memberIds,
  );

  static String? validName(String name) {
    final trimmed = name.trim();
    final length = trimmed.runes.length;
    return length >= 1 && length <= nameMax ? trimmed : null;
  }
}

List<FriendGroup> sortGroups(Iterable<FriendGroup> groups) =>
    [...groups]..sort((a, b) => compareTurkish(a.name, b.name));

abstract final class FriendCode {
  static const length = 8;
  static const alphabet = InviteCode.alphabet;

  static String forUser(String userId) {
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

  static String display(String code) => code.length == length
      ? '${code.substring(0, 4)} ${code.substring(4)}'
      : code;
}
