import 'dart:io';

import 'package:etkinlik_organizatoru/app/theme/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// The story feature is called "Anı Hikâyeleri" (step 8c). The old name
// was another company's campaign name; it must not come back, and the
// story cards must not look like that campaign's cards.

/// This file: the only one allowed to contain the banned word.
const _self = 'test/lint/naming_test.dart';

/// Built from parts so the word itself appears here only as a pattern.
final _banned = RegExp(
  'wrap'
  'ped',
  caseSensitive: false,
);

Iterable<File> _textFiles(String root) => Directory(root)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => RegExp(r'\.(dart|md|yaml|json|sql|txt)$').hasMatch(f.path));

String _rel(File f) => f.path.replaceAll(r'\', '/');

void main() {
  test('the old feature name appears nowhere in lib/, test/, docs/', () {
    final hits = <String>[];
    final files = [
      for (final root in ['lib', 'test', 'docs']) ..._textFiles(root),
    ];
    for (final file in files) {
      if (_rel(file) == _self) continue;
      final lines = file.readAsLinesSync();
      for (final (i, line) in lines.indexed) {
        if (_banned.hasMatch(line)) hits.add('${_rel(file)}:${i + 1}');
      }
    }
    expect(hits, isEmpty);
  });

  test('no third-party brand name in the app code', () {
    final hits = [
      for (final file in _textFiles('lib'))
        if (file.readAsStringSync().toLowerCase().contains('spotify'))
          _rel(file),
    ];
    expect(hits, isEmpty);
  });

  test('story card colors stay clear of the campaign green', () {
    // #1DB954 is the green to avoid; anything with a similar hue and
    // strong saturation is too close.
    final banned = HSVColor.fromColor(const Color(0xFF1DB954));
    for (final gradient in AppGradients.memoryStories) {
      for (final color in gradient.colors) {
        final hsv = HSVColor.fromColor(color);
        final hueDistance = (hsv.hue - banned.hue).abs() % 360;
        final distance = hueDistance > 180 ? 360 - hueDistance : hueDistance;
        expect(
          distance > 40 || hsv.saturation < 0.3,
          isTrue,
          reason: '$color is too close to ${const Color(0xFF1DB954)}',
        );
      }
    }
  });
}
