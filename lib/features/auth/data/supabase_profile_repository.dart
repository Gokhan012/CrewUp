import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logging/app_logger.dart';

import '../domain/app_user.dart';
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
}
