import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/storage_files.dart';

abstract final class AvatarFiles {
  static StorageFileApi _bucket(SupabaseClient client) =>
      client.storage.from(StorageFiles.avatars);

  static String? publicUrl(SupabaseClient client, String? path) =>
      path == null || path.isEmpty ? null : _bucket(client).getPublicUrl(path);

  static Map<String, dynamic> resolve(
    SupabaseClient client,
    Map<String, dynamic> row,
  ) => {...row, 'avatar_url': publicUrl(client, row['avatar_url'] as String?)};
}
