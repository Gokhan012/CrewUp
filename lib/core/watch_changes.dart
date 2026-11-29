import 'dart:async';

/// A stream of [read]'s current value: once on listen, then after every
/// event of [changes]. Used by the in-memory fakes to behave like live
/// backend queries.
///
/// With [isFailure], errors thrown by [read] that it accepts (e.g. "not
/// my conversation") go to the stream; any other error is thrown as
/// before. Cancelling the listener stops listening to [changes] and
/// closes the stream.
Stream<T> watchChanges<T>(
  List<Stream<void>> changes,
  T Function() read, {
  bool Function(Object error)? isFailure,
}) {
  late final StreamController<T> controller;
  final subscriptions = <StreamSubscription<void>>[];
  void emit() {
    if (controller.isClosed) return;
    try {
      controller.add(read());
    } catch (error, stack) {
      if (isFailure == null || !isFailure(error)) rethrow;
      controller.addError(error, stack);
    }
  }

  controller = StreamController<T>(
    onListen: () {
      emit();
      for (final stream in changes) {
        subscriptions.add(stream.listen((_) => emit()));
      }
    },
    onCancel: () async {
      for (final s in subscriptions) {
        await s.cancel();
      }
      await controller.close();
    },
  );
  return controller.stream;
}
