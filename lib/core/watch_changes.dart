import 'dart:async';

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
