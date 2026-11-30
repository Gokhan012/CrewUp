abstract interface class SessionStore {
  Future<String?> readUserId();

  Future<void> writeUserId(String userId);

  Future<void> clear();
}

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
