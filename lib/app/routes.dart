/// Route paths of the app.
abstract final class AppRoutes {
  /// While the saved session is restored at start.
  static const splash = '/splash';
  static const login = '/login';
  static const signUp = '/sign-up';
  static const forgotPassword = '/forgot-password';

  static const home = '/home';
  static const events = '/events';
  static const friends = '/friends';

  /// "Oluştur" tab: the create hub.
  static const create = '/create';
  static const messages = '/messages';
  static String chat(String conversationId) => '/chat/$conversationId';
  static const createEvent = '/create-event';

  static String friend(String userId) => '$friends/$userId';

  /// "Engellenenler" (from the friends tab's menu).
  static const blockedUsers = '$friends/blocked';
  static const joinEvent = '/join';

  /// The signed-in user's own profile (header avatar of every tab).
  static const profile = '/profile';
  static const editProfile = '$profile/edit';
  static const changePassword = '$profile/password';
  static const about = '$profile/about';
  static const licenses = '$profile/licenses';

  // Above the tabs, so back returns to the profile.
  static const profileTasks = '$profile/tasks';
  static const profileBlocked = '$profile/blocked';
  static const search = '/search';
  static const notifications = '/notifications';

  // "Öne Çıkanlar" on the home screen.
  static const calendar = '/calendar';
  static const myTasks = '/my-tasks';
  static const myBalances = '/my-balances';
  static const pendingPolls = '/pending-polls';
  static const myMemories = '/my-memories';
  static String joinWithCode(String code) => '$joinEvent?code=$code';

  static const eventPattern = '/event/:id';
  static String event(String id) => '/event/$id';
  static String editEvent(String id) => '/event/$id/edit';
  static String eventPoll(String id) => '/event/$id/poll';
  static String eventTasks(String id) => '/event/$id/tasks';
  static String eventExpenses(String id, {int? tab}) =>
      tab == null ? '/event/$id/expenses' : '/event/$id/expenses?tab=$tab';
  static String eventAlbum(String id) => '/event/$id/album';
  static String eventViewer(String id) => '/event/$id/viewer';
  static String eventSummary(String id) => '/event/$id/summary';
  static String eventMemoryStories(String id) => '/event/$id/stories';
  static const memories = '/memories';
  static String newExpense(String id) => '/event/$id/expenses/new';
  static String editExpense(String id, String expenseId) =>
      '/event/$id/expenses/$expenseId/edit';

  /// Debug builds only; open with or without a signed-in user.
  static const debugLog = '/debug/log';

  /// Pages a signed-out user may see.
  static const signedOutPaths = {login, signUp, forgotPassword};
}
