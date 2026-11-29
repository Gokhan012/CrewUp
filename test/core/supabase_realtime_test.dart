import 'dart:async';

import 'package:etkinlik_organizatoru/core/logging/app_logger.dart';
import 'package:etkinlik_organizatoru/core/supabase_realtime.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands in for a Realtime channel: counts opens and releases and keeps
/// the refresh callback the channel would call on changes and reconnects.
class _FakeChannels {
  var opened = 0;
  var released = 0;
  void Function()? refresh;

  int get open => opened - released;

  Future<void> Function() connect(void Function() refresh) {
    opened++;
    this.refresh = refresh;
    return () async => released++;
  }
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  setUp(AppLogger.clear);

  test('fetches on listen and again on every change or reconnect', () async {
    final channels = _FakeChannels();
    var value = 1;
    final seen = <int>[];
    final sub = liveQuery(
      fetch: () async => value,
      connect: channels.connect,
    ).listen(seen.add);
    await _settle();
    value = 2;
    channels.refresh!(); // a change
    await _settle();
    value = 3;
    channels.refresh!(); // subscribed again after a reconnect
    await _settle();
    expect(seen, [1, 2, 3]);
    expect(channels.opened, 1, reason: 'a reconnect reuses the channel');
    await sub.cancel();
  });

  test('cancel releases the channel and closes the stream', () async {
    final channels = _FakeChannels();
    var done = false;
    final sub = liveQuery(
      fetch: () async => 1,
      connect: channels.connect,
    ).listen(null, onDone: () => done = true);
    await _settle();
    await sub.cancel();
    expect(channels.open, 0);
    expect(done, isFalse, reason: 'a cancelled listener gets no done event');

    // The controller is closed: a late refresh adds nothing and throws nothing.
    channels.refresh!();
    await _settle();
  });

  test('repeated listen/cancel cycles leave no channel open', () async {
    final channels = _FakeChannels();
    for (var i = 0; i < 20; i++) {
      final sub = liveQuery(
        fetch: () async => i,
        connect: channels.connect,
      ).listen(null);
      await _settle();
      expect(channels.open, 1);
      await sub.cancel();
    }
    expect(channels.opened, 20);
    expect(channels.open, 0);
  });

  test('a fetch that finishes after the cancel is dropped', () async {
    final channels = _FakeChannels();
    final pending = Completer<int>();
    final seen = <int>[];
    final sub = liveQuery(
      fetch: () => pending.future,
      connect: channels.connect,
    ).listen(seen.add);
    await _settle();
    await sub.cancel();
    pending.complete(1);
    await _settle();
    expect(seen, isEmpty);
    expect(channels.open, 0);
  });

  test('a never-listened query opens no channel', () async {
    final channels = _FakeChannels();
    liveQuery(fetch: () async => 1, connect: channels.connect);
    await _settle();
    expect(channels.opened, 0);
  });

  test('fetch errors are logged and forwarded unchanged', () async {
    final channels = _FakeChannels();
    const failure = FormatException('mapped');
    Object? received;
    final sub = liveQuery<int>(
      fetch: () async => throw failure,
      connect: channels.connect,
    ).listen(null, onError: (Object e) => received = e);
    await _settle();
    expect(received, same(failure));
    // One error entry (its stack lines carry the same prefix).
    expect(
      AppLogger.recent.where((l) => l.contains('op=realtime.refresh')),
      hasLength(1),
    );
    await sub.cancel();
  });

  test('the channel is released even when the stream errored', () async {
    final channels = _FakeChannels();
    final sub = liveQuery<int>(
      fetch: () async => throw const FormatException('x'),
      connect: channels.connect,
    ).listen(null, onError: (_) {});
    await _settle();
    await sub.cancel();
    expect(channels.open, 0);
  });
}
