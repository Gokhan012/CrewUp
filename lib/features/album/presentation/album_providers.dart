import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../events/presentation/events_providers.dart';
import '../data/fake_photo_repository.dart';
import '../data/photo_repository.dart';
import '../domain/photo.dart';
import 'photo_picker.dart';

final photoRepositoryProvider = Provider<PhotoRepository>((ref) {
  final repository = FakePhotoRepository(
    events: ref.watch(fakeEventRepositoryProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final photoPickerProvider = Provider<PhotoPicker>(
  (ref) => ImagePickerPhotoPicker(),
);

final eventPhotosProvider = StreamProvider.autoDispose
    .family<List<Photo>, String>(
      (ref, eventId) => ref.watch(photoRepositoryProvider).watchPhotos(eventId),
    );

final myPhotosProvider = StreamProvider.autoDispose<List<Photo>>((ref) {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return Stream.value(const []);
  return ref.watch(photoRepositoryProvider).watchRecentPhotosForUser(userId);
});

final seenStoriesProvider = NotifierProvider<SeenStories, Set<String>>(
  SeenStories.new,
);

class SeenStories extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.watch(currentUserProvider.select((u) => u?.id));
    return const {};
  }

  void markSeen(String key) => state = {...state, key};
}
