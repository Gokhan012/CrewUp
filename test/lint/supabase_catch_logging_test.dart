import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The body of the block that starts at the first `{` at or after [from].
String _blockFrom(String source, int from) {
  final start = source.indexOf('{', from);
  var depth = 0;
  for (var i = start; i < source.length; i++) {
    if (source[i] == '{') depth++;
    if (source[i] == '}' && --depth == 0) {
      return source.substring(start, i + 1);
    }
  }
  return source.substring(start);
}

void main() {
  test('every catch in lib/**/supabase_*.dart calls AppLogger.error', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) {
          final name = f.uri.pathSegments.last;
          return name.startsWith('supabase_') && name.endsWith('.dart');
        })
        .toList();
    expect(files, isNotEmpty);

    // `catch (e)`, `on X catch (e)` and `on X {` without a catch.
    final catchStart = RegExp(r'\bcatch\s*\(|\}\s*on\s+[\w<>?]+\s*\{');
    final missing = <String>[];
    var checked = 0;
    for (final file in files) {
      final path = file.path.replaceAll(r'\', '/');
      final source = file.readAsStringSync();
      for (final match in catchStart.allMatches(source)) {
        checked++;
        if (!_blockFrom(source, match.start + 1).contains('AppLogger.error(')) {
          final line = '\n'.allMatches(source.substring(0, match.start)).length;
          missing.add('$path:${line + 1}');
        }
      }
    }
    expect(checked, greaterThan(0));
    expect(missing, isEmpty, reason: 'catch blocks without AppLogger.error');
  });
}
