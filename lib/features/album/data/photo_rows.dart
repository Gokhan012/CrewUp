import '../domain/photo.dart';

abstract final class PhotoRows {
  static String path(Map<String, dynamic> row) => row['storage_path'] as String;

  static Photo photo(Map<String, dynamic> row, {required String source}) =>
      Photo(
        id: row['id'] as String,
        eventId: row['event_id'] as String,
        uploaderId: row['uploader_id'] as String,
        source: source,
        width: (row['width'] as num).toInt(),
        height: (row['height'] as num).toInt(),
        createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
      );
}
