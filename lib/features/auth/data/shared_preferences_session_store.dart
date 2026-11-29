import 'package:shared_preferences/shared_preferences.dart';

import 'session_store.dart';

/// [SessionStore] on the device's shared preferences.
class SharedPreferencesSessionStore implements SessionStore {
  SharedPreferencesSessionStore([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _key = 'fake_session_user_id';

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> readUserId() => _preferences.getString(_key);

  @override
  Future<void> writeUserId(String userId) =>
      _preferences.setString(_key, userId);

  @override
  Future<void> clear() => _preferences.remove(_key);
}
