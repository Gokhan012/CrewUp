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

  final String source;
  final int width;
  final int height;
  final DateTime createdAt;

  static const _generatedPrefix = 'generated:';

  static String generatedSource(int seed) => '$_generatedPrefix$seed';

  bool get isRemote => source.isEmpty || source.startsWith('https://');

  bool get isGenerated => source.startsWith(_generatedPrefix);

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
