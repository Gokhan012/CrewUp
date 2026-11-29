import 'dart:async';

import 'package:etkinlik_organizatoru/core/watch_changes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'emits on listen and after each change; cancel stops listening',
    () async {
      final changes = StreamController<void>.broadcast();
      var value = 1;
      final seen = <int>[];
      final sub = watchChanges([changes.stream], () => value).listen(seen.add);
      await Future<void>.delayed(Duration.zero);
      value = 2;
      changes.add(null);
      await Future<void>.delayed(Duration.zero);
      expect(seen, [1, 2]);

      await sub.cancel();
      expect(changes.hasListener, isFalse);
      await changes.close();
    },
  );

  test('accepted failures go to the stream, others are thrown', () async {
    final failing = watchChanges<int>(
      const [],
      () => throw const FormatException('yok'),
      isFailure: (e) => e is FormatException,
    );
    await expectLater(failing, emitsError(isA<FormatException>()));

    final errors = <Object>[];
    await runZonedGuarded(() async {
      watchChanges<int>(const [], () => throw StateError('x')).listen((_) {});
      await Future<void>.delayed(Duration.zero);
    }, (e, _) => errors.add(e));
    expect(errors.single, isA<StateError>());
  });
}
