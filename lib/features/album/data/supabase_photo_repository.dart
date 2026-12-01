import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/storage_files.dart';
import '../../../core/supabase_realtime.dart';
import '../domain/memories.dart';
import '../domain/photo.dart';
import '../domain/photo_failure.dart';
import 'photo_repository.dart';
import 'photo_rows.dart';
import 'signed_url_cache.dart';
import 'supabase_photo_errors.dart';

class SupabasePhotoRepository implements PhotoRepository {
  SupabasePhotoRepository(this._client);

  final SupabaseClient _client;
  final _urls = SignedUrlCache();

  static const _recentLimit = 500;
  static const _signBatch = 100;

  StorageFileApi get _files => _client.storage.from(StorageFiles.eventPhotos);

  Future<T> _guard<T>(String operation, Future<T> Function() action) async {
    try {
      return await action();
    } catch (error, stack) {
      AppLogger.error('ALBUM', operation, error, stack);
      throw mapPhotoError(error);
    }
  }

  Future<Map<String, String>> _sign(
    List<String> paths,
    Duration lifetime,
  ) async {
    final urls = <String, String>{};
    for (var i = 0; i < paths.length; i += _signBatch) {
      final batch = paths.skip(i).take(_signBatch).toList();
      final results = await _files.createSignedUrlsResult(
        batch,
        lifetime.inSeconds,
      );
      for (final result in results) {
        if (result is SignedUrlSuccess) urls[result.path] = result.signedUrl;
      }
    }
    return urls;
  }

  Future<List<Photo>> _photos(List<Map<String, dynamic>> rows) async {
    final urls = await _urls.resolve(rows.map(PhotoRows.path), _sign);
    return newestFirst([
      for (final row in rows)
        PhotoRows.photo(row, source: urls[PhotoRows.path(row)] ?? ''),
    ]);
  }

  @override
  Stream<List<Photo>> watchPhotos(String eventId) => realtimeQuery(
    client: _client,
    name: 'photos-$eventId',
    fetch: () => _guard('album.watch', () async {
      return _photos(
        await _client
            .from('photos')
            .select()
            .eq('event_id', eventId)
            .order('created_at', ascending: false),
      );
    }),
    listen: (channel, refresh) => channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'photos',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'event_id',
        value: eventId,
      ),
      callback: (_) => refresh(),
    ),
  );

  @override
  Stream<List<Photo>> watchRecentPhotosForUser(String userId) => realtimeQuery(
    client: _client,
    name: 'my-photos',
    fetch: () => _guard('album.watchRecent', () async {
      return _photos(
        await _client
            .from('photos')
            .select()
            .order('created_at', ascending: false)
            .limit(_recentLimit),
      );
    }),
    listen: (channel, refresh) => channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'photos',
          callback: (_) => refresh(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'event_members',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) => refresh(),
        ),
  );

  @override
  Future<List<Photo>> addPhotos(
    String eventId,
    List<PickedPhoto> files, {
    required String userId,
  }) => _guard('album.add', () async {
    if (files.length > PhotoRules.maxPerUpload) {
      throw const TooManyPhotosInUpload();
    }
    await _client.rpc(
      'check_photo_upload',
      params: {'p_event_id': eventId, 'p_count': files.length},
    );
    final paths = await _upload(eventId, userId, files);
    final dynamic rows;
    try {
      rows = await _client.rpc(
        'add_photos',
        params: {
          'p_event_id': eventId,
          'p_paths': paths,
          'p_widths': [for (final file in files) file.width],
          'p_heights': [for (final file in files) file.height],
        },
      );
    } on PostgrestException catch (error, stack) {
      AppLogger.error('ALBUM', 'album.add.record', error, stack);
      await _discard(paths);
      rethrow;
    }
    return _photos((rows as List<dynamic>).cast());
  });

  Future<List<String>> _upload(
    String eventId,
    String userId,
    List<PickedPhoto> files,
  ) async {
    final uploaded = <String>[];
    try {
      for (final file in files) {
        final path = '$eventId/$userId/${StorageFiles.randomName(file.path)}';
        await _files.upload(
          path,
          File(file.path),
          fileOptions: FileOptions(
            contentType: StorageFiles.contentTypeOf(file.path),
          ),
        );
        uploaded.add(path);
      }
      return uploaded;
    } catch (error, stack) {
      AppLogger.error('ALBUM', 'album.add.upload', error, stack);
      await _discard(uploaded);
      rethrow;
    }
  }

  Future<void> _discard(List<String> paths) async {
    if (paths.isEmpty) return;
    try {
      await _files.remove(paths);
    } catch (error, stack) {
      AppLogger.error('ALBUM', 'album.discard', error, stack);
    }
  }

  @override
  Future<void> deletePhoto(String photoId, {required String userId}) =>
      _guard('album.delete', () async {
        final path = await _client.rpc(
          'delete_photo',
          params: {'p_photo_id': photoId},
        );
        _urls.remove(path as String);
        await _discard([path]);
      });
}

Future<void> removeEventPhotoFiles(
  SupabaseClient client,
  String eventId,
) async {
  final rows = await client
      .from('photos')
      .select('storage_path')
      .eq('event_id', eventId);
  if (rows.isEmpty) return;
  await client.storage.from(StorageFiles.eventPhotos).remove([
    for (final row in rows) PhotoRows.path(row),
  ]);
}
