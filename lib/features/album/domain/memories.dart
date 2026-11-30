import 'photo.dart';

class PhotoStory {
  const PhotoStory({
    required this.eventId,
    required this.uploaderId,
    required this.photos,
  });

  final String eventId;
  final String uploaderId;

  final List<Photo> photos;

  Photo get latest => photos.last;

  String get key => '$eventId|$uploaderId|${latest.id}';
}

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

List<Photo> newestFirst(Iterable<Photo> photos) =>
    photos.toList()..sort((a, b) => _oldestFirst(b, a));

int _oldestFirst(Photo a, Photo b) {
  final byTime = a.createdAt.compareTo(b.createdAt);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}
