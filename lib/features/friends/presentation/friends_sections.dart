import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/share.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../../messages/presentation/conversations_screen.dart';
import '../domain/friend.dart';
import '../domain/friend_groups.dart';
import 'friend_group_sheets.dart';
import 'friend_sheets.dart';
import 'invite_to_event_sheet.dart';
import '../../../core/clock.dart';
import '../../../core/relative_time.dart';
import 'friend_widgets.dart';
import 'friends_providers.dart';
import 'friends_strings.dart';

/// The sections' list padding, ending above the bottom navigation.
EdgeInsets _listPadding(BuildContext context) => EdgeInsets.fromLTRB(
  AppSpacing.screen,
  AppSpacing.xs,
  AppSpacing.screen,
  AppSpacing.scrollBottom(context),
);

/// "Arkadaşlarım": search, chips (Tümü, Favoriler, Ortak etkinlik,
/// Gruplar), favorites pinned on top, quick actions per friend.
class MyFriendsSection extends ConsumerStatefulWidget {
  const MyFriendsSection({super.key, required this.overview});

  final FriendsOverview overview;

  @override
  ConsumerState<MyFriendsSection> createState() => _MyFriendsSectionState();
}

class _MyFriendsSectionState extends ConsumerState<MyFriendsSection> {
  final _search = TextEditingController();
  FriendFilter _filter = FriendFilter.all;

  /// "Kullanıcılarda ara" results for the current query.
  List<UserMatch>? _users;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _searchUsers() async {
    final me = ref.read(currentUserProvider)?.id;
    if (me == null) return;
    final query = _search.text;
    final found = await ref
        .read(friendRepositoryProvider)
        .searchUsers(query, userId: me);
    if (mounted && _search.text == query) setState(() => _users = found);
  }

  Future<void> _shareCode() async {
    final code = await ref.read(myFriendCodeProvider.future);
    await ref.read(textSharerProvider)(FriendsStrings.shareCodeText(code));
  }

  @override
  Widget build(BuildContext context) {
    final overview = widget.overview;
    final query = _search.text.trim();
    final matching = filterFriends(overview.friends, query);
    final shown = applyFriendFilter(matching, _filter);
    return ListView(
      key: const PageStorageKey('friends-mine'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: _listPadding(context),
      children: [
        TextField(
          key: const ValueKey('friends-search'),
          controller: _search,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: FriendsStrings.searchHint,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: FriendsStrings.clearSearch,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() {
                      _search.clear();
                      _users = null;
                    }),
                  ),
          ),
          onChanged: (_) => setState(() => _users = null),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final f in FriendFilter.values)
              ChoiceChip(
                key: ValueKey('friends-filter-${f.name}'),
                label: Text(FriendsStrings.filter(f)),
                selected: _filter == f,
                showCheckmark: false,
                onSelected: (_) => setState(() => _filter = f),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (_filter == FriendFilter.groups)
          _Groups(groups: overview.groups)
        else if (overview.friends.isEmpty)
          EmptyState(
            key: const ValueKey('friends-empty'),
            icon: Icons.group_outlined,
            message: FriendsStrings.noFriends,
            actions: [
              GradientButton(
                label: FriendsStrings.addFriend,
                showArrow: false,
                onPressed: () => showAddFriendSheet(context),
              ),
              OutlinedButton.icon(
                key: const ValueKey('share-my-code'),
                onPressed: _shareCode,
                icon: const Icon(Icons.share_rounded),
                label: const Text(FriendsStrings.shareMyCode),
              ),
            ],
          )
        else ...[
          if (shown.isEmpty)
            Text(
              matching.isEmpty
                  ? FriendsStrings.noMatch
                  : _filter == FriendFilter.favorites
                  ? FriendsStrings.noFavorites
                  : FriendsStrings.noShared,
              style: AppTextStyles.bodySecondary,
            ),
          for (final f in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: FriendRow(
                key: ValueKey('friend-${f.profile.id}'),
                friend: f,
              ),
            ),
          // No friend matches: look among all users.
          if (matching.isEmpty &&
              query.runes.length >= userSearchMinLength) ...[
            if (_users == null)
              OutlinedButton.icon(
                key: const ValueKey('search-users'),
                onPressed: _searchUsers,
                icon: const Icon(Icons.person_search_rounded),
                label: const Text(FriendsStrings.searchUsers),
              )
            else ...[
              const SectionTitle(FriendsStrings.users),
              if (_users!.isEmpty)
                const Text(
                  FriendsStrings.noUsers,
                  style: AppTextStyles.bodySecondary,
                ),
              for (final m in _users!)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: UserMatchRow(
                    key: ValueKey('user-${m.profile.id}'),
                    match: m,
                    onAction: () async {
                      final done = await runFriendAction(
                        context,
                        ref,
                        (repo, me) =>
                            repo.sendRequest(m.profile.id, userId: me),
                        success: FriendsStrings.requestSent,
                      );
                      if (done) await _searchUsers();
                    },
                  ),
                ),
            ],
          ],
        ],
      ],
    );
  }
}

/// A friend with the star, "Mesaj gönder" and "Etkinliğe davet et".
class FriendRow extends ConsumerWidget {
  const FriendRow({super.key, required this.friend});

  final Friend friend;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = friend.profile.id;
    return PersonRow(
      profile: friend.profile,
      subtitle: FriendsStrings.sharedSummary(
        friend.sharedEventIds.length,
        friend.lastSharedEventTitle,
      ),
      subtitleMaxLines: 2,
      onTap: () => context.push(AppRoutes.friend(id)),
      trailing: [
        IconButton(
          key: ValueKey('favorite-$id'),
          tooltip: friend.favorite
              ? FriendsStrings.unfavorite
              : FriendsStrings.favorite,
          isSelected: friend.favorite,
          icon: const Icon(Icons.star_border_rounded),
          selectedIcon: const Icon(
            Icons.star_rounded,
            color: AppColors.tileOrange,
          ),
          onPressed: () => runFriendAction(
            context,
            ref,
            (repo, me) => repo.toggleFavorite(id, userId: me),
          ),
        ),
        IconButton(
          key: ValueKey('message-$id'),
          tooltip: FriendsStrings.message,
          icon: const Icon(Icons.chat_bubble_outline_rounded),
          onPressed: () => openChatWith(context, ref, id),
        ),
        IconButton(
          key: ValueKey('invite-$id'),
          tooltip: FriendsStrings.inviteToEvent,
          icon: const Icon(Icons.event_available_outlined),
          onPressed: () => showInviteToEventSheet(context, friend.profile),
        ),
      ],
    );
  }
}

class _Groups extends ConsumerWidget {
  const _Groups({required this.groups});

  final List<FriendGroup> groups;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canAdd = groups.length < FriendGroup.maxGroups;
    final newGroup = OutlinedButton.icon(
      key: const ValueKey('group-new'),
      onPressed: canAdd ? () => showGroupEditor(context) : null,
      icon: const Icon(Icons.group_add_outlined),
      label: const Text(FriendsStrings.newGroup),
    );
    if (groups.isEmpty) {
      return EmptyState(
        key: const ValueKey('groups-empty'),
        icon: Icons.groups_2_outlined,
        message: FriendsStrings.noGroups,
        actions: [newGroup],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final g in groups)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: AppCard(
              key: ValueKey('group-${g.id}'),
              onTap: () => showGroupEditor(context, group: g),
              child: Row(
                children: [
                  const Icon(Icons.groups_2_outlined, color: AppColors.accent),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.title.copyWith(fontSize: 15),
                        ),
                        Text(
                          FriendsStrings.memberCount(g.memberIds.length),
                          style: AppTextStyles.bodySecondary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AvatarStack(userIds: g.memberIds, max: 3),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        newGroup,
      ],
    );
  }
}

/// "İstekler": incoming (Kabul / Reddet) and outgoing (İptal). Reddet and
/// İptal hide the row at once and happen only when the snack bar closes
/// without "Geri al".
class RequestsSection extends ConsumerStatefulWidget {
  const RequestsSection({super.key, required this.overview});

  final FriendsOverview overview;

  @override
  ConsumerState<RequestsSection> createState() => _RequestsSectionState();
}

class _RequestsSectionState extends ConsumerState<RequestsSection> {
  /// Rows removed optimistically, waiting for their snack bar.
  final _pending = <String>{};

  void _later(
    String otherId,
    String message,
    Future<void> Function(String me) commit,
  ) {
    final me = ref.read(currentUserProvider)?.id;
    if (me == null) return;
    setState(() => _pending.add(otherId));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          // Snack bars with an action stay until dismissed by default;
          // this one must close on its own, or the change never happens.
          persist: false,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: FriendsStrings.undo,
            onPressed: () {
              if (mounted) setState(() => _pending.remove(otherId));
            },
          ),
        ),
      ).closed.then((reason) async {
        if (reason == SnackBarClosedReason.action) return;
        try {
          await commit(me);
        } catch (_) {
          // Already gone (e.g. answered elsewhere): nothing to undo.
        }
        if (mounted) setState(() => _pending.remove(otherId));
      });
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(friendRepositoryProvider);
    final incoming = [
      for (final r in widget.overview.incoming)
        if (!_pending.contains(r.profile.id)) r,
    ];
    final outgoing = [
      for (final r in widget.overview.outgoing)
        if (!_pending.contains(r.profile.id)) r,
    ];
    return ListView(
      key: const PageStorageKey('friends-requests'),
      padding: _listPadding(context),
      children: [
        if (incoming.isEmpty && outgoing.isEmpty)
          const EmptyState(
            key: ValueKey('requests-empty'),
            icon: Icons.mark_email_read_outlined,
            message: FriendsStrings.noRequests,
          ),
        if (incoming.isNotEmpty) ...[
          SectionTitle(
            FriendsStrings.incoming,
            trailing: Text(
              '${incoming.length}',
              style: AppTextStyles.bodySecondary,
            ),
          ),
          for (final r in incoming)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: PersonRow(
                key: ValueKey('incoming-${r.profile.id}'),
                profile: r.profile,
                subtitle: _requestTime(ref, r.sentAt),
                trailing: [
                  TextButton(
                    onPressed: () => _later(
                      r.profile.id,
                      FriendsStrings.declined,
                      (me) => repo.declineRequest(r.profile.id, userId: me),
                    ),
                    child: const Text(FriendsStrings.decline),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  FilledButton(
                    onPressed: () => runFriendAction(
                      context,
                      ref,
                      (repo, me) =>
                          repo.acceptRequest(r.profile.id, userId: me),
                      success: FriendsStrings.accepted,
                    ),
                    child: const Text(FriendsStrings.accept),
                  ),
                ],
              ),
            ),
        ],
        if (outgoing.isNotEmpty) ...[
          SectionTitle(
            FriendsStrings.outgoing,
            trailing: Text(
              '${outgoing.length}',
              style: AppTextStyles.bodySecondary,
            ),
          ),
          for (final r in outgoing)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: PersonRow(
                key: ValueKey('outgoing-${r.profile.id}'),
                profile: r.profile,
                subtitle: _requestTime(ref, r.sentAt),
                trailing: [
                  OutlinedButton(
                    onPressed: () => _later(
                      r.profile.id,
                      FriendsStrings.cancelled,
                      (me) => repo.cancelRequest(r.profile.id, userId: me),
                    ),
                    child: const Text(FriendsStrings.cancel),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// "Keşfet": suggestions with a reason, "Ekle" (undoable) and "Gizle".
class DiscoverSection extends ConsumerWidget {
  const DiscoverSection({super.key, required this.overview});

  final FriendsOverview overview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestions = overview.suggestions;
    return ListView(
      key: const PageStorageKey('friends-discover'),
      padding: _listPadding(context),
      children: [
        const SectionTitle(FriendsStrings.suggestions),
        if (suggestions.isEmpty)
          const Text(
            FriendsStrings.noSuggestions,
            key: ValueKey('suggestions-empty'),
            style: AppTextStyles.bodySecondary,
          ),
        for (final s in suggestions)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: PersonRow(
              key: ValueKey('suggestion-${s.profile.id}'),
              profile: s.profile,
              subtitle: FriendsStrings.reason(s),
              subtitleMaxLines: 2,
              trailing: [
                if (s.requested)
                  OutlinedButton(
                    onPressed: () => runFriendAction(
                      context,
                      ref,
                      (repo, me) =>
                          repo.cancelRequest(s.profile.id, userId: me),
                    ),
                    child: const Text(FriendsStrings.requested),
                  )
                else
                  FilledButton.icon(
                    onPressed: () => runFriendAction(
                      context,
                      ref,
                      (repo, me) => repo.sendRequest(s.profile.id, userId: me),
                    ),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: const Text(FriendsStrings.add),
                  ),
                IconButton(
                  key: ValueKey('hide-${s.profile.id}'),
                  tooltip: FriendsStrings.hide,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => runFriendAction(
                    context,
                    ref,
                    (repo, me) => repo.hideSuggestion(s.profile.id, userId: me),
                    success: FriendsStrings.hidden,
                  ),
                ),
              ],
            ),
          ),
        if (overview.hiddenSuggestions > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('show-hidden'),
              onPressed: () => runFriendAction(
                context,
                ref,
                (repo, me) => repo.restoreSuggestions(userId: me),
              ),
              icon: const Icon(Icons.visibility_outlined),
              label: Text(
                FriendsStrings.showHidden(overview.hiddenSuggestions),
              ),
            ),
          ),
      ],
    );
  }
}

/// "2 gün önce" for request times.
String _requestTime(WidgetRef ref, DateTime at) =>
    relativeTime(at, ref.read(clockProvider)());
