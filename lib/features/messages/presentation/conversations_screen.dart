import '../../../core/formatters.dart';
import '../../../core/widgets/snack.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/turkish_text.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/count_badge.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/clock.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/fade_switcher.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../friends/presentation/friend_widgets.dart';
import '../../friends/presentation/friends_providers.dart';
import '../domain/message.dart';
import '../../profile/presentation/widgets/profile_action.dart';
import 'messages_providers.dart';
import 'messages_strings.dart';

/// "13:05" today, "Dün", otherwise "12 Kas".
String conversationTime(DateTime at, DateTime now) {
  final day = DateTime(at.year, at.month, at.day);
  final today = DateTime(now.year, now.month, now.day);
  final days = today.difference(day).inDays;
  if (days == 0) return DateFormat.Hm('tr_TR').format(at);
  if (days == 1) return MessagesStrings.yesterday;
  return formatShortDate(at);
}

/// True while [openChatWith] runs: a double tap opens the chat once.
bool _openingChat = false;

/// Opens (or creates) the conversation with [otherId] and shows it.
Future<void> openChatWith(
  BuildContext context,
  WidgetRef ref,
  String otherId,
) async {
  final me = ref.read(currentUserProvider)?.id;
  if (me == null || _openingChat) return;
  _openingChat = true;
  try {
    final id = await ref
        .read(messageRepositoryProvider)
        .openConversation(otherId, userId: me);
    if (context.mounted) context.push(AppRoutes.chat(id));
  } catch (error) {
    final failure = error is MessageFailure
        ? error
        : UnknownMessageFailure(error);
    if (context.mounted) showMessage(context, MessagesStrings.failure(failure));
  } finally {
    _openingChat = false;
  }
}

/// My conversations: last message, time and unread count; search by the
/// friend's name and an "Okunmamış" filter.
class ConversationsScreen extends ConsumerStatefulWidget {
  const ConversationsScreen({super.key});

  @override
  ConsumerState<ConversationsScreen> createState() =>
      _ConversationsScreenState();
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen> {
  final _search = TextEditingController();
  bool _unreadOnly = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _newMessage(BuildContext context, WidgetRef ref) async {
    final friends =
        ref.read(friendsOverviewProvider).value?.friends ?? const [];
    final otherId = await showAppSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              const Text(
                MessagesStrings.pickFriend,
                style: AppTextStyles.title,
              ),
              const SizedBox(height: 12),
              if (friends.isEmpty)
                const Text(
                  MessagesStrings.noFriendsToMessage,
                  style: AppTextStyles.bodySecondary,
                ),
              for (final f in friends) ...[
                PersonRow(
                  key: ValueKey('pick-${f.profile.id}'),
                  profile: f.profile,
                  subtitle: '',
                  onTap: () => Navigator.pop(sheetContext, f.profile.id),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
    if (otherId != null && context.mounted) {
      await openChatWith(context, ref, otherId);
    }
  }

  /// [list] for the search text and the unread filter.
  List<ConversationPreview> _filtered(List<ConversationPreview> list) {
    final q = turkishLowerCase(_search.text.trim());
    return [
      for (final c in list)
        if ((!_unreadOnly || c.unread > 0) &&
            (q.isEmpty || turkishLowerCase(c.other.fullName).contains(q)))
          c,
    ];
  }

  Widget _filters() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextField(
        key: const ValueKey('conversations-search'),
        controller: _search,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: MessagesStrings.searchHint,
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: MessagesStrings.clearSearch,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(_search.clear),
                ),
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      FilterChip(
        key: const ValueKey('conversations-unread'),
        label: const Text(MessagesStrings.unreadOnly),
        selected: _unreadOnly,
        onSelected: (on) => setState(() => _unreadOnly = on),
      ),
      const SizedBox(height: 12),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final conversations = ref.watch(conversationsProvider);
    final me = ref.watch(currentUserProvider.select((user) => user?.id)) ?? '';
    final now = ref.watch(clockProvider)();
    // Kept alive for the "Yeni mesaj" sheet.
    ref.watch(friendsOverviewProvider);

    return Scaffold(
      appBar: AppHeader.title(
        MessagesStrings.title,
        actions: [
          HeaderAction(
            tooltip: MessagesStrings.newMessage,
            icon: Icons.edit_square,
            onTap: () => _newMessage(context, ref),
          ),
          const ProfileAction(),
        ],
      ).asAppBar(),
      body: FadeSwitcher(
        child: conversations.when(
          skipLoadingOnReload: true,
          loading: () => const SkeletonList(
            key: ValueKey('conversations-loading'),
            count: 4,
          ),
          error: (_, _) => Padding(
            key: const ValueKey('conversations-error'),
            padding: const EdgeInsets.all(20),
            child: EmptyState(
              icon: Icons.cloud_off_rounded,
              message: MessagesStrings.loadError,
              actions: [
                OutlinedButton(
                  onPressed: () => ref.invalidate(conversationsProvider),
                  child: const Text(MessagesStrings.retry),
                ),
              ],
            ),
          ),
          data: (list) => list.isEmpty
              ? ListView(
                  key: const ValueKey('conversations-empty'),
                  padding: EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    AppSpacing.scrollBottom(context),
                  ),
                  children: [
                    EmptyState(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: MessagesStrings.empty,
                      message: MessagesStrings.emptyBody,
                      actions: [
                        FilledButton(
                          onPressed: () => context.go(AppRoutes.friends),
                          child: const Text(MessagesStrings.toFriends),
                        ),
                      ],
                    ),
                  ],
                )
              : ListView(
                  key: const ValueKey('conversations-list'),
                  padding: EdgeInsets.fromLTRB(
                    20,
                    4,
                    20,
                    AppSpacing.scrollBottom(context),
                  ),
                  children: [
                    _filters(),
                    if (_filtered(list).isEmpty)
                      Text(
                        _unreadOnly && _search.text.trim().isEmpty
                            ? MessagesStrings.noUnread
                            : MessagesStrings.noMatch,
                        key: const ValueKey('conversations-no-match'),
                        style: AppTextStyles.bodySecondary,
                      ),
                    for (final c in _filtered(list)) ...[
                      PersonRow(
                        key: ValueKey('conversation-${c.conversationId}'),
                        profile: c.other,
                        subtitle: _preview(c.lastMessage, me),
                        badge: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (c.lastMessage != null)
                              Text(
                                conversationTime(c.lastMessage!.sentAt, now),
                                style: AppTextStyles.label,
                              ),
                            const SizedBox(height: 4),
                            CountBadge(c.unread),
                          ],
                        ),
                        onTap: () =>
                            context.push(AppRoutes.chat(c.conversationId)),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  static String _preview(Message? m, String me) {
    if (m == null) return MessagesStrings.noMessagesYet;
    final text = m.text.replaceAll('\n', ' ');
    return m.senderId == me ? '${MessagesStrings.you}$text' : text;
  }
}
