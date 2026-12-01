abstract final class AppRoutes {
  static const splash = '/splash';
  static const login = '/login';
  static const signUp = '/sign-up';
  static const forgotPassword = '/forgot-password';
  static const resetPassword = '/reset-password';

  static const home = '/home';
  static const events = '/events';
  static const friends = '/friends';

  static const create = '/create';
  static const messages = '/messages';
  static String chat(String conversationId) => '/chat/$conversationId';
  static const createEvent = '/create-event';

  static String friend(String userId) => '$friends/$userId';

  static const blockedUsers = '$friends/blocked';
  static const joinEvent = '/join';

  static const profile = '/profile';
  static const editProfile = '$profile/edit';
  static const changePassword = '$profile/password';
  static const about = '$profile/about';
  static const licenses = '$profile/licenses';

  static const profileTasks = '$profile/tasks';
  static const profileBlocked = '$profile/blocked';
  static const search = '/search';
  static const notifications = '/notifications';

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

  static const debugLog = '/debug/log';

  static const signedOutPaths = {login, signUp, forgotPassword};
}
