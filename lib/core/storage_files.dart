import 'dart:math';

abstract final class StorageFiles {
  static const eventPhotos = 'event-photos';
  static const avatars = 'avatars';

  static const _types = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'heic': 'image/heic',
    'heif': 'image/heif',
  };

  static String extensionOf(String path) {
    final name = path.split(RegExp(r'[/\\]')).last;
    final dot = name.lastIndexOf('.');
    final extension = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    return _types.containsKey(extension) ? extension : 'jpg';
  }

  static String contentTypeOf(String path) => _types[extensionOf(path)]!;

  static String randomName(String localPath, [Random? random]) {
    final source = random ?? Random.secure();
    final hex = [
      for (var i = 0; i < 16; i++)
        source.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    return '$hex.${extensionOf(localPath)}';
  }
}
