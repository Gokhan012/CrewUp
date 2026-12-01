import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/storage_files.dart';

import '../domain/app_user.dart';
import '../domain/auth_failure.dart';
import 'avatar_files.dart';
import 'profile_repository.dart';
import 'supabase_auth_mapping.dart';

class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<AppUser?> getProfile(String userId) async {
    try {
      final row = await _client
          .from('profiles')
          .select('id, full_name, avatar_url')
          .eq('id', userId)
          .maybeSingle();
      if (row == null) return null;
      final me = _client.auth.currentUser;
      return appUserFromProfileRow(
        AvatarFiles.resolve(_client, row),
        email: me?.id == userId ? me?.email ?? '' : '',
      );
    } on PostgrestException catch (error, stack) {
      AppLogger.error('PROFILE', 'profile.get', error, stack);
      return null;
    }
  }

  @override
  Future<AppUser> updateProfile({
    required String userId,
    required String fullName,
    String? Function()? avatarUrl,
  }) async {
    AppLogger.info('PROFILE', 'profile.update start');
    try {
      final me = _client.auth.currentUser;
      if (me == null) throw const SessionEnded();
      if (avatarUrl == null) {
        return await _save(me, profileUpdateRow(fullName: fullName));
      }
      final before = await _client
          .from('profiles')
          .select('avatar_url')
          .eq('id', me.id)
          .maybeSingle();
      final localPath = avatarUrl();
      final uploaded = localPath == null
          ? null
          : await _upload(me.id, localPath);
      final AppUser saved;
      try {
        saved = await _save(
          me,
          profileUpdateRow(fullName: fullName, avatarPath: () => uploaded),
        );
      } on PostgrestException catch (error, stack) {
        AppLogger.error('PROFILE', 'profile.update.row', error, stack);
        await _remove(uploaded);
        rethrow;
      }
      await _remove(before?['avatar_url'] as String?);
      return saved;
    } catch (error, stack) {
      AppLogger.error('PROFILE', 'profile.update', error, stack);
      throw mapProfileError(error);
    }
  }

  Future<AppUser> _save(User me, Map<String, dynamic> values) async {
    final row = await _client
        .from('profiles')
        .update(values)
        .eq('id', me.id)
        .select('id, full_name, avatar_url')
        .maybeSingle();
    if (row == null) throw const UnknownAuthFailure('no profile row');
    AppLogger.info('PROFILE', 'profile.update ok');
    return appUserFromProfileRow(
      AvatarFiles.resolve(_client, row),
      email: me.email ?? '',
    );
  }

  StorageFileApi get _files => _client.storage.from(StorageFiles.avatars);

  Future<String> _upload(String userId, String localPath) async {
    final path = '$userId/${StorageFiles.randomName(localPath)}';
    await _files.upload(
      path,
      File(localPath),
      fileOptions: FileOptions(
        contentType: StorageFiles.contentTypeOf(localPath),
      ),
    );
    return path;
  }

  Future<void> _remove(String? path) async {
    if (path == null) return;
    try {
      await _files.remove([path]);
    } catch (error, stack) {
      AppLogger.error('PROFILE', 'profile.removePhoto', error, stack);
    }
  }
}
