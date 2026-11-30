import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'logging/app_logger.dart';

var _channelCounter = 0;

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
