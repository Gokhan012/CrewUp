import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logging/app_logger.dart';

import '../domain/app_user.dart';
import '../domain/auth_failure.dart';
import 'profile_repository.dart';
import 'supabase_auth_mapping.dart';

/// [ProfileRepository] on the `profiles` table. RLS shows my own profile
/// and those of people I share an event with; others read as null.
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
        row,
        email: me?.id == userId ? me?.email ?? '' : '',
      );
    } on PostgrestException catch (error, stack) {
      AppLogger.error('PROFILE', 'profile.get', error, stack);
      return null;
    }
  }

  /// [avatarUrl] is ignored: there is no avatar storage yet.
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
      // Always my own row, whatever the caller passed (RLS agrees).
      final row = await _client
          .from('profiles')
          .update(profileUpdateRow(fullName: fullName))
          .eq('id', me.id)
          .select('id, full_name, avatar_url')
          .maybeSingle();
      if (row == null) throw const UnknownAuthFailure('no profile row');
      AppLogger.info('PROFILE', 'profile.update ok');
      return appUserFromProfileRow(row, email: me.email ?? '');
    } catch (error, stack) {
      AppLogger.error('PROFILE', 'profile.update', error, stack);
      throw mapProfileError(error);
    }
  }
}
