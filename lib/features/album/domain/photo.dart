/// A photo in an event's album. Maps 1:1 to a row of the future `photos`
/// table (id, event_id, uploader_id, source, width, height, created_at).
class Photo {
  const Photo({
    required this.id,
    required this.eventId,
    required this.uploaderId,
    required this.source,
    required this.width,
    required this.height,
    required this.createdAt,
  });

  final String id;
  final String eventId;
  final String uploaderId;

  /// Where the image is: a local file path now, the Storage path in the
  /// Supabase step, or `generated:<seed>` for the fake's seed photos (an
  /// original drawing, never a real image).
  final String source;
  final int width;
  final int height;
  final DateTime createdAt;

  static const _generatedPrefix = 'generated:';

  static String generatedSource(int seed) => '$_generatedPrefix$seed';

  bool get isGenerated => source.startsWith(_generatedPrefix);

  /// The seed of a generated photo; null for real images.
  int? get generatedSeed => isGenerated
      ? int.tryParse(source.substring(_generatedPrefix.length))
      : null;

  @override
  bool operator ==(Object other) =>
      other is Photo &&
      other.id == id &&
      other.eventId == eventId &&
      other.uploaderId == uploaderId &&
      other.source == source &&
      other.width == width &&
      other.height == height &&
      other.createdAt == createdAt;

  @override
  int get hashCode =>
      Object.hash(id, eventId, uploaderId, source, width, height, createdAt);

  @override
  String toString() => 'Photo($id, $eventId, $uploaderId)';
}

/// An image picked on the device, ready to upload.
class PickedPhoto {
  const PickedPhoto({
    required this.path,
    required this.width,
    required this.height,
  });

  final String path;
  final int width;
  final int height;
}

abstract final class PhotoRules {
  static const maxPerUpload = 20;
  static const maxPerEvent = 200;
}
