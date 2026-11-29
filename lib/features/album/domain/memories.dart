import 'photo.dart';

/// One story card on the home row: the photos one person added to one
/// event recently.
class PhotoStory {
  const PhotoStory({
    required this.eventId,
    required this.uploaderId,
    required this.photos,
  });

  final String eventId;
  final String uploaderId;

  /// Oldest first (viewing order); never empty.
  final List<Photo> photos;

  Photo get latest => photos.last;

  /// Changes when new photos arrive, so a seen story becomes unseen again.
  String get key => '$eventId|$uploaderId|${latest.id}';
}

/// Story cards for the home "Anılar" row: one per (event, uploader) pair
/// with photos from the last [window] before [now], newest pair first
/// (by its latest photo), at most [limit].
List<PhotoStory> recentStories(
  List<Photo> photos,
  DateTime now, {
  Duration window = const Duration(days: 7),
  int limit = 10,
}) {
  final from = now.subtract(window);
  final groups = <String, List<Photo>>{};
  for (final photo in photos) {
    if (photo.createdAt.isBefore(from) || photo.createdAt.isAfter(now)) {
      continue;
    }
    groups
        .putIfAbsent('${photo.eventId}|${photo.uploaderId}', () => [])
        .add(photo);
  }
  final stories = [
    for (final group in groups.values)
      PhotoStory(
        eventId: group.first.eventId,
        uploaderId: group.first.uploaderId,
        photos: group..sort(_oldestFirst),
      ),
  ]..sort((a, b) => _oldestFirst(b.latest, a.latest));
  return stories.take(limit).toList();
}

/// Photos of one event, newest first, for album grids and covers.
List<Photo> newestFirst(Iterable<Photo> photos) =>
    photos.toList()..sort((a, b) => _oldestFirst(b, a));

int _oldestFirst(Photo a, Photo b) {
  final byTime = a.createdAt.compareTo(b.createdAt);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}
