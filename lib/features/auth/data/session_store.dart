/// Remembers who was signed in, across app restarts (fake mode only;
/// supabase_flutter persists its own session). Holds a user id, never a
/// password or token.
abstract interface class SessionStore {
  Future<String?> readUserId();

  Future<void> writeUserId(String userId);

  Future<void> clear();
}

/// [SessionStore] in memory: for tests, which never touch the plugin.
class InMemorySessionStore implements SessionStore {
  InMemorySessionStore([this.userId]);

  String? userId;

  @override
  Future<String?> readUserId() async => userId;

  @override
  Future<void> writeUserId(String userId) async => this.userId = userId;

  @override
  Future<void> clear() async => userId = null;
}
