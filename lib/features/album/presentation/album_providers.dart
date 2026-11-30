import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../events/presentation/events_providers.dart';
import '../data/fake_photo_repository.dart';
import '../data/photo_repository.dart';
import '../domain/photo.dart';
import 'photo_picker.dart';

/// The photo backend. The Supabase step replaces the fake here.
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

/// Photos of an event, newest first.
final eventPhotosProvider = StreamProvider.autoDispose
    .family<List<Photo>, String>(
      (ref, eventId) => ref.watch(photoRepositoryProvider).watchPhotos(eventId),
    );

/// Photos of all my events, newest first; follows user switches.
final myPhotosProvider = StreamProvider.autoDispose<List<Photo>>((ref) {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return Stream.value(const []);
  return ref.watch(photoRepositoryProvider).watchRecentPhotosForUser(userId);
});

/// Story keys the current user has opened (memory only, reset on user
/// switch).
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
