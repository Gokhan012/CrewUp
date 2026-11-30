import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/capabilities.dart';
import '../core/core_strings.dart';
import '../core/logging/debug_log_screen.dart';
import '../core/motion.dart';
import '../core/widgets/app_header.dart';
import '../core/widgets/coming_soon_screen.dart';
import '../core/widgets/fade_through_branches.dart';
import '../features/album/presentation/album_screen.dart';
import '../features/album/presentation/memories.dart';
import '../features/album/presentation/photo_viewer_screen.dart';
import '../features/auth/presentation/auth_providers.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/sign_up_screen.dart';
import '../features/auth/presentation/splash_screen.dart';
import '../features/create/presentation/create_screen.dart';
import '../features/create/presentation/create_wizard_screen.dart';
import '../features/events/presentation/event_detail_screen.dart';
import '../features/events/presentation/event_form_screen.dart';
import '../features/events/presentation/events_screen.dart';
import '../features/events/presentation/join_event_screen.dart';
import '../features/expenses/presentation/expense_form_screen.dart';
import '../features/expenses/presentation/expenses_screen.dart';
import '../features/friends/presentation/blocked_screen.dart';
import '../features/friends/presentation/friend_detail_screen.dart';
import '../features/friends/presentation/friends_screen.dart';
import '../features/highlights/presentation/calendar_screen.dart';
import '../features/highlights/presentation/highlights_strings.dart';
import '../features/highlights/presentation/my_balances_screen.dart';
import '../features/highlights/presentation/my_memories_screen.dart';
import '../features/highlights/presentation/my_tasks_screen.dart';
import '../features/highlights/presentation/pending_polls_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/home/presentation/home_shell.dart';
import '../features/home/presentation/home_strings.dart';
import '../features/messages/presentation/chat_screen.dart';
import '../features/messages/presentation/conversations_screen.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import '../features/poll/presentation/poll_screen.dart';
import '../features/profile/presentation/about_screen.dart';
import '../features/profile/presentation/change_password_screen.dart';
import '../features/profile/presentation/edit_profile_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/profile/presentation/widgets/profile_action.dart';
import '../features/search/presentation/search_screen.dart';
import '../features/summary/presentation/summary_screen.dart';
import '../features/tasks/presentation/tasks_screen.dart';
import '../features/memory_stories/presentation/memory_stories_screen.dart';
import 'routes.dart';

/// A tab that is not built yet, with the tabs' header.
Widget _comingSoonTab(String title) => ComingSoonScreen(
  title: title,
  appBar: AppHeader.title(title, actions: const [ProfileAction()]).asAppBar(),
);

final routerProvider = Provider<GoRouter>((ref) {
  // Re-runs the redirect whenever another user (or nobody) is signed in.
  // Only the id: a refresh while the edit screen pops after saving a new
  // name would bring that screen back.
  final userId = ValueNotifier<String?>(ref.read(currentUserProvider)?.id);
  // ...and once the saved session is restored.
  final ready = ValueNotifier<bool>(ref.read(authReadyProvider));
  // Fixed per mode; read once.
  final capabilities = ref.read(capabilitiesProvider);
  ref.listen(
    currentUserProvider.select((u) => u?.id),
    (_, next) => userId.value = next,
  );
  ref.listen(authReadyProvider, (_, next) => ready.value = next);
  // Created now, so it hears a session that ends at start.
  ref.listen(sessionExpiredProvider, (_, _) {});

  final router = GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: Listenable.merge([userId, ready]),
    redirect: (context, state) {
      if (state.matchedLocation == AppRoutes.debugLog) return null;
      final onSplash = state.matchedLocation == AppRoutes.splash;
      if (!ready.value) return onSplash ? null : AppRoutes.splash;
      if (onSplash) {
        return userId.value == null ? AppRoutes.login : AppRoutes.home;
      }
      final onSignedOutPage = AppRoutes.signedOutPaths.contains(
        state.matchedLocation,
      );
      if (userId.value == null) return onSignedOutPage ? null : AppRoutes.login;
      if (onSignedOutPage) return AppRoutes.home;
      return null;
    },
    routes: [
      if (kDebugMode)
        GoRoute(
          path: AppRoutes.debugLog,
          pageBuilder: motionPage((_) => const DebugLogScreen()),
        ),
      GoRoute(
        path: AppRoutes.splash,
        pageBuilder: motionPage(
          (_) => const SplashScreen(),
          motion: PageMotion.fadeThrough,
        ),
      ),
      GoRoute(
        path: AppRoutes.login,
        pageBuilder: motionPage(
          (_) => const LoginScreen(),
          motion: PageMotion.fadeThrough,
        ),
      ),
      GoRoute(
        path: AppRoutes.signUp,
        pageBuilder: motionPage((_) => const SignUpScreen()),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        pageBuilder: motionPage((_) => const ForgotPasswordScreen()),
      ),
      GoRoute(
        path: AppRoutes.createEvent,
        pageBuilder: motionPage(
          (_) => const CreateWizardScreen(),
          motion: PageMotion.modal,
        ),
      ),
      GoRoute(
        path: AppRoutes.joinEvent,
        pageBuilder: motionPage(
          (state) =>
              JoinEventScreen(initialCode: state.uri.queryParameters['code']),
        ),
      ),
      GoRoute(
        path: AppRoutes.eventPattern,
        pageBuilder: motionPage(
          (state) => EventDetailScreen(
            eventId: state.pathParameters['id']!,
            heroTag: state.extra is String ? state.extra as String : null,
          ),
        ),
        routes: [
          GoRoute(
            path: 'edit',
            pageBuilder: motionPage(
              (state) => EventFormScreen(eventId: state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: 'poll',
            pageBuilder: motionPage(
              (state) => PollScreen(eventId: state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: 'album',
            pageBuilder: motionPage(
              (state) => AlbumScreen(eventId: state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: 'viewer',
            pageBuilder: motionPage(
              (state) => PhotoViewerScreen(
                eventId: state.pathParameters['id']!,
                args: state.extra as PhotoViewerArgs?,
              ),
              motion: PageMotion.modal,
            ),
          ),
          GoRoute(
            path: 'stories',
            pageBuilder: motionPage(
              (state) =>
                  MemoryStoriesScreen(eventId: state.pathParameters['id']!),
              motion: PageMotion.modal,
            ),
          ),
          GoRoute(
            path: 'summary',
            pageBuilder: motionPage(
              (state) => SummaryScreen(eventId: state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: 'tasks',
            pageBuilder: motionPage(
              (state) => TasksScreen(eventId: state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: 'expenses',
            pageBuilder: motionPage(
              (state) => ExpensesScreen(
                eventId: state.pathParameters['id']!,
                initialTab:
                    int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0,
              ),
            ),
            routes: [
              GoRoute(
                path: 'new',
                pageBuilder: motionPage(
                  (state) =>
                      ExpenseFormScreen(eventId: state.pathParameters['id']!),
                ),
              ),
              GoRoute(
                path: ':expenseId/edit',
                pageBuilder: motionPage(
                  (state) => ExpenseFormScreen(
                    eventId: state.pathParameters['id']!,
                    expenseId: state.pathParameters['expenseId'],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.profile,
        pageBuilder: motionPage((_) => const ProfileScreen()),
        routes: [
          GoRoute(
            path: 'edit',
            pageBuilder: motionPage((_) => const EditProfileScreen()),
          ),
          GoRoute(
            path: 'password',
            pageBuilder: motionPage((_) => const ChangePasswordScreen()),
          ),
          GoRoute(
            path: 'about',
            pageBuilder: motionPage((_) => const AboutScreen()),
          ),
          GoRoute(
            path: 'licenses',
            pageBuilder: motionPage(
              (_) => const LicensePage(
                applicationName: CoreStrings.appName,
                applicationVersion: CoreStrings.appVersion,
              ),
            ),
          ),
          GoRoute(
            path: 'tasks',
            pageBuilder: motionPage(
              (_) => capabilities.tasks
                  ? const MyTasksScreen()
                  : const ComingSoonScreen(title: HighlightsStrings.tasksTitle),
            ),
          ),
          GoRoute(
            path: 'blocked',
            pageBuilder: motionPage(
              (_) => capabilities.friends
                  ? const BlockedScreen()
                  : const ComingSoonScreen(title: HomeStrings.navFriends),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/chat/:id',
        pageBuilder: motionPage(
          (state) => capabilities.friends
              ? ChatScreen(conversationId: state.pathParameters['id']!)
              : const ComingSoonScreen(title: HomeStrings.navMessages),
        ),
      ),
      GoRoute(
        path: AppRoutes.memories,
        pageBuilder: motionPage((_) => const MemoriesScreen()),
      ),
      // The tabs. Each branch keeps its own navigator, so a tab keeps its
      // state and scroll position while another one is shown; switching
      // fades through (FadeThroughBranches). Branch order = HomeShell's
      // *Branch constants.
      StatefulShellRoute(
        pageBuilder: (context, state, shell) => MotionPage<void>(
          key: state.pageKey,
          motion: PageMotion.fadeThrough,
          reduced: Motion.reduced(context),
          child: HomeShell(shell: shell),
        ),
        navigatorContainerBuilder: (_, shell, children) =>
            FadeThroughBranches(index: shell.currentIndex, children: children),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                pageBuilder: motionPage(
                  (_) => const HomeScreen(),
                  motion: PageMotion.fadeThrough,
                ),
              ),
              // Opened from the home screen; the bottom navigation stays,
              // as in 04-arama.png and 05-bildirimler.png.
              GoRoute(
                path: AppRoutes.search,
                pageBuilder: motionPage((_) => const SearchScreen()),
              ),
              GoRoute(
                path: AppRoutes.notifications,
                pageBuilder: motionPage((_) => const NotificationsScreen()),
              ),
              // "Öne Çıkanlar"; a hidden tile's screen shows "Yakında".
              GoRoute(
                path: AppRoutes.calendar,
                pageBuilder: motionPage((_) => const CalendarScreen()),
              ),
              for (final (path, enabled, title, screen) in [
                (
                  AppRoutes.myTasks,
                  capabilities.tasks,
                  HighlightsStrings.tasksTitle,
                  const MyTasksScreen(),
                ),
                (
                  AppRoutes.myBalances,
                  capabilities.expenses,
                  HighlightsStrings.balancesTitle,
                  const MyBalancesScreen(),
                ),
                (
                  AppRoutes.pendingPolls,
                  capabilities.poll,
                  HighlightsStrings.pollsTitle,
                  const PendingPollsScreen(),
                ),
                (
                  AppRoutes.myMemories,
                  capabilities.album || capabilities.memoryStories,
                  HighlightsStrings.memoriesTitle,
                  const MyMemoriesScreen(),
                ),
              ])
                GoRoute(
                  path: path,
                  pageBuilder: motionPage(
                    (_) => enabled ? screen : ComingSoonScreen(title: title),
                  ),
                ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.events,
                pageBuilder: motionPage(
                  (_) => const EventsScreen(),
                  motion: PageMotion.fadeThrough,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.create,
                pageBuilder: motionPage(
                  (_) => const CreateScreen(),
                  motion: PageMotion.fadeThrough,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.messages,
                pageBuilder: motionPage(
                  (_) => capabilities.friends
                      ? const ConversationsScreen()
                      : _comingSoonTab(HomeStrings.navMessages),
                  motion: PageMotion.fadeThrough,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.friends,
                pageBuilder: motionPage(
                  (_) => capabilities.friends
                      ? const FriendsScreen()
                      : _comingSoonTab(HomeStrings.navFriends),
                  motion: PageMotion.fadeThrough,
                ),
                routes: [
                  // Before ':id', which would match "blocked" too.
                  GoRoute(
                    path: 'blocked',
                    pageBuilder: motionPage(
                      (_) => capabilities.friends
                          ? const BlockedScreen()
                          : const ComingSoonScreen(
                              title: HomeStrings.navFriends,
                            ),
                    ),
                  ),
                  GoRoute(
                    path: ':id',
                    pageBuilder: motionPage(
                      (state) => FriendDetailScreen(
                        userId: state.pathParameters['id']!,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    userId.dispose();
    ready.dispose();
  });
  return router;
});
