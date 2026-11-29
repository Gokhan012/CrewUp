import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'logging/app_logger.dart';

var _channelCounter = 0;

/// A live query: emits [fetch]'s result on listen, again once the realtime
/// channel is subscribed (to catch changes made in between), and after
/// every change the channel set up by [listen] reports. Realtime only says
/// "something changed"; the data always comes from a fresh RLS-checked
/// select. Errors from [fetch] (already mapped by the caller) are logged
/// and go to the stream. Cancelling removes the channel and closes the
/// stream.
Stream<T> realtimeQuery<T>({
  required SupabaseClient client,
  required String name,
  required Future<T> Function() fetch,
  required RealtimeChannel Function(
    RealtimeChannel channel,
    void Function() refresh,
  )
  listen,
}) => liveQuery(
  fetch: fetch,
  connect: (refresh) {
    final channel =
        listen(client.channel('$name-${_channelCounter++}'), refresh)
          ..subscribe((status, _) {
            if (status == RealtimeSubscribeStatus.subscribed) refresh();
          });
    return () => client.removeChannel(channel);
  },
);

/// The lifecycle of [realtimeQuery] without Supabase: on listen it calls
/// [connect] once (which may call `refresh` any number of times, e.g. on
/// every change or reconnect) and fetches; on cancel it awaits the release
/// function [connect] returned and closes the stream. Results that arrive
/// after the cancel are dropped.
@visibleForTesting
Stream<T> liveQuery<T>({
  required Future<T> Function() fetch,
  required Future<void> Function() Function(void Function() refresh) connect,
}) {
  late final StreamController<T> controller;
  Future<void> Function()? release;
  var closed = false;

  Future<void> refresh() async {
    try {
      final value = await fetch();
      if (!closed) controller.add(value);
    } catch (error, stack) {
      AppLogger.error('REALTIME', 'realtime.refresh', error, stack);
      if (!closed) controller.addError(error, stack);
    }
  }

  controller = StreamController<T>(
    onListen: () {
      release = connect(refresh);
      refresh();
    },
    onCancel: () async {
      closed = true;
      try {
        await release?.call();
      } finally {
        release = null;
        await controller.close();
      }
    },
  );
  return controller.stream;
}
