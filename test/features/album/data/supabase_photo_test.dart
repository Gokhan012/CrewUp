import 'package:etkinlik_organizatoru/features/album/data/photo_rows.dart';
import 'package:etkinlik_organizatoru/features/album/data/signed_url_cache.dart';
import 'package:etkinlik_organizatoru/features/album/data/supabase_photo_errors.dart';
import 'package:etkinlik_organizatoru/features/album/domain/photo_failure.dart';
import 'package:etkinlik_organizatoru/features/album/presentation/photo_image.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('errors', () {
    PhotoFailure raised(String code) =>
        mapPhotoError(PostgrestException(message: code, code: 'P0001'));
    expect(raised('EVENT_NOT_FOUND'), isA<PhotoNotFound>());
    expect(raised('PHOTO_NOT_FOUND'), isA<PhotoNotFound>());
    expect(raised('NOT_MEMBER'), isA<PhotoMembersOnly>());
    expect(raised('DECLINED_CANT_ADD'), isA<PhotoDeclinedMember>());
    expect(raised('NOT_UPLOADER'), isA<PhotoUploaderOnly>());
    expect(raised('TOO_MANY_PHOTOS'), isA<TooManyPhotosInUpload>());
    expect(raised('ALBUM_FULL'), isA<AlbumFull>());
    expect(raised('INVALID_INPUT'), isA<UnknownPhotoFailure>());
    expect(
      mapPhotoError(const StorageException('x', statusCode: 'ClientException')),
      isA<PhotoNetworkFailure>(),
    );
    expect(
      mapPhotoError(const StorageException('x', statusCode: '413')),
      isA<UnknownPhotoFailure>(),
    );
  });

  test('rows; remote sources use the network', () {
    final row = {
      'id': 'p1',
      'event_id': 'e1',
      'uploader_id': 'u1',
      'storage_path': 'e1/u1/x.jpg',
      'width': 800,
      'height': 600,
      'created_at': '2026-11-20T07:30:00+00:00',
    };
    final photo = PhotoRows.photo(row, source: 'https://x.supabase.co/a.jpg');
    expect(PhotoRows.path(row), 'e1/u1/x.jpg');
    expect((photo.width, photo.height), (800, 600));
    expect(photo.isGenerated, isFalse);
    expect(photoImageProvider(photo), isA<NetworkImage>());
    expect(photoImageProvider(photo, thumbnail: true), isA<ResizeImage>());
    final local = PhotoRows.photo(row, source: '/tmp/a.jpg');
    expect(photoImageProvider(local), isA<FileImage>());
  });

  group('signed urls', () {
    var now = DateTime(2026, 12, 1);
    late SignedUrlCache cache;
    late List<List<String>> calls;

    Future<Map<String, String>> sign(List<String> paths, Duration _) async {
      calls.add(paths);
      return {
        for (final p in paths)
          if (p != 'gone') p: '$p?${calls.length}',
      };
    }

    setUp(() {
      now = DateTime(2026, 12, 1);
      cache = SignedUrlCache(clock: () => now);
      calls = [];
    });

    test('are kept, so a photo keeps its source between refreshes', () async {
      expect(await cache.resolve(['a'], sign), {'a': 'a?1'});
      expect(await cache.resolve(['a', 'b'], sign), {'a': 'a?1', 'b': 'b?2'});
      expect(calls, [
        ['a'],
        ['b'],
      ]);
    });

    test('are renewed before they expire', () async {
      await cache.resolve(['a'], sign);
      now = now.add(const Duration(hours: 11));
      expect(await cache.resolve(['a'], sign), {'a': 'a?1'});
      now = now.add(const Duration(hours: 2));
      expect(await cache.resolve(['a'], sign), {'a': 'a?2'});
    });

    test('a missing file is left out; a removed one is forgotten', () async {
      expect(await cache.resolve(['gone'], sign), isEmpty);
      await cache.resolve(['a'], sign);
      cache.remove('a');
      expect(await cache.resolve(['a'], sign), {'a': 'a?3'});
    });
  });
}
