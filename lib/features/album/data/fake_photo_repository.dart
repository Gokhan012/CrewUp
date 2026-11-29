import 'dart:async';

import '../../../core/watch_changes.dart';
import '../../events/data/fake_event_repository.dart';
import '../../events/domain/event_member.dart';
import '../../notifications/domain/app_notification.dart';
import '../../notifications/domain/notification_recipients.dart';
import '../domain/memories.dart';
import '../domain/photo.dart';
import '../domain/photo_failure.dart';
import 'fake_photo_seed.dart';
import 'photo_repository.dart';

/// In-memory [PhotoRepository] that enforces the same rules as the backend.
/// Picked files stay where the picker put them (lost on restart). Reads
/// events, memberships and the clock from [events].
class FakePhotoRepository implements PhotoRepository {
  FakePhotoRepository({
    required this.events,
    this.delay = const Duration(milliseconds: 600),
    bool seed = true,
  }) {
    if (seed) _photos.addAll(fakeSeedPhotos(events.now()));
  }

  final FakeEventRepository events;

  /// Artificial latency on every write, so upload progress is visible.
  final Duration delay;

  final List<Photo> _photos = [];
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  @override
  Stream<List<Photo>> watchPhotos(String eventId) =>
      _watch(() => newestFirst(_photos.where((p) => p.eventId == eventId)));

  @override
  Stream<List<Photo>> watchRecentPhotosForUser(String userId) => _watch(
    () => newestFirst(
      _photos.where((p) => events.findMembership(p.eventId, userId) != null),
    ),
  );

  @override
  Future<List<Photo>> addPhotos(
    String eventId,
    List<PickedPhoto> files, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    if (events.findEvent(eventId) == null) throw const PhotoNotFound();
    final member =
        events.findMembership(eventId, userId) ??
        (throw const PhotoMembersOnly());
    if (member.rsvp == Rsvp.no && !member.isOwner) {
      throw const PhotoDeclinedMember();
    }
    if (files.length > PhotoRules.maxPerUpload) {
      throw const TooManyPhotosInUpload();
    }
    final existing = _photos.where((p) => p.eventId == eventId).length;
    if (existing + files.length > PhotoRules.maxPerEvent) {
      throw const AlbumFull();
    }
    final now = events.now();
    final added = [
      for (final file in files)
        Photo(
          id: 'new-photo-${_nextId++}',
          eventId: eventId,
          uploaderId: userId,
          source: file.path,
          width: file.width,
          height: file.height,
          createdAt: now,
        ),
    ];
    _photos.addAll(added);
    if (added.isNotEmpty) {
      _notify();
      events.notify(
        NotificationType.photosAdded,
        eventId,
        userId,
        NotificationRecipients.photosAdded(events.membersOf(eventId), userId),
        {
          NotificationParams.count: added.length,
          NotificationParams.photoIds: [for (final p in added) p.id].join(','),
        },
      );
    }
    return added;
  }

  @override
  Future<void> deletePhoto(String photoId, {required String userId}) async {
    await Future<void>.delayed(delay);
    final photo =
        _photos.where((p) => p.id == photoId).firstOrNull ??
        (throw const PhotoNotFound());
    if (photo.uploaderId != userId) throw const PhotoUploaderOnly();
    _photos.remove(photo);
    _notify();
  }

  void dispose() => _changes.close();

  /// Emits [read]'s current value on listen and after every photo, event
  /// or membership change.
  Stream<T> _watch<T>(T Function() read) =>
      watchChanges([_changes.stream, events.changes], read);

  void _notify() => _changes.add(null);
}
