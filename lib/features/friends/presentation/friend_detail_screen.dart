import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_state.dart';
import '../../../core/widgets/fade_switcher.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../create/domain/create_prefill.dart';
import '../../create/domain/create_wizard.dart';
import '../../create/presentation/create_wizard_controller.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../../messages/presentation/conversations_screen.dart';
import '../domain/friend.dart';
import '../domain/friendship.dart';
import 'invite_to_event_sheet.dart';
import 'friend_widgets.dart';
import 'friends_providers.dart';
import 'friends_strings.dart';

/// A friend: avatar, name and favorite star; Mesaj gönder, Etkinliğe davet
/// et, Etkinlik planla; shared events, mutual friends; unfriend and block
/// (with confirmation).
class FriendDetailScreen extends ConsumerWidget {
  const FriendDetailScreen({super.key, required this.userId});

  final String userId;

  Future<void> _unfriend(BuildContext context, WidgetRef ref, Friend f) async {
    final ok = await showConfirmDialog(
      context,
      title: FriendsStrings.unfriendTitle(f.profile.firstName),
      body: FriendsStrings.unfriendBody,
      action: FriendsStrings.unfriend,
      cancel: FriendsStrings.confirmCancel,
    );
    if (!ok || !context.mounted) return;
    final done = await runFriendAction(
      context,
      ref,
      (repo, me) => repo.unfriend(userId, userId: me),
      success: FriendsStrings.unfriended,
    );
    if (done && context.mounted && context.canPop()) context.pop();
  }

  Future<void> _block(BuildContext context, WidgetRef ref, Friend f) async {
    final ok = await showConfirmDialog(
      context,
      title: FriendsStrings.blockTitle(f.profile.firstName),
      body: FriendsStrings.blockBody,
      action: FriendsStrings.block,
      cancel: FriendsStrings.confirmCancel,
    );
    if (!ok || !context.mounted) return;
    final done = await runFriendAction(
      context,
      ref,
      (repo, me) => repo.block(userId, userId: me),
      success: FriendsStrings.blocked,
    );
    if (done && context.mounted && context.canPop()) context.pop();
  }

  /// "Etkinlik planla": the create wizard with this friend chosen (after
  /// asking if it would replace an unfinished draft).
  Future<void> _plan(BuildContext context, WidgetRef ref) async {
    final draft = ref.read(createWizardProvider);
    if (draft != null && draft.hasContent) {
      final ok = await showConfirmDialog(
        context,
        title: FriendsStrings.replacePlanTitle,
        body: FriendsStrings.replacePlanBody,
        action: FriendsStrings.replacePlan,
        cancel: FriendsStrings.confirmCancel,
      );
      if (!ok || !context.mounted) return;
    }
    ref
        .read(createWizardProvider.notifier)
        .startFromPrefill(
          CreatePrefill.withFriends([userId]),
          WizardSource.friends,
          step: WizardStep.type,
        );
    if (context.mounted) context.push(AppRoutes.createEvent);
  }

  /// A mutual friend: their page if they are my friend, otherwise a small
  /// card with only their name and avatar.
  void _openMutual(
    BuildContext context,
    FriendsOverview overview,
    PublicProfile p,
  ) {
    if (overview.friend(p.id) != null) {
      context.push(AppRoutes.friend(p.id));
      return;
    }
    showAppSheet<void>(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          0,
          AppSpacing.screen,
          AppSpacing.xxl,
        ),
        child: Row(
          children: [
            UserAvatar(
              userId: p.id,
              name: p.fullName,
              avatarUrl: p.avatarUrl,
              size: 56,
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(child: Text(p.fullName, style: AppTextStyles.title)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(friendsOverviewProvider);
    final myEvents = ref.watch(myEventsProvider).value ?? const [];
    final friend = overview.value?.friend(userId);

    final Widget body;
    if (overview.hasError && !overview.hasValue) {
      body = Padding(
        key: const ValueKey('friend-error'),
        padding: AppSpacing.screenPadding,
        child: ErrorState(
          message: FriendsStrings.loadError,
          onRetry: () => ref.invalidate(friendsOverviewProvider),
        ),
      );
    } else if (!overview.hasValue) {
      body = const SkeletonList(key: ValueKey('friend-loading'), count: 3);
    } else if (friend == null) {
      body = Padding(
        key: const ValueKey('friend-missing'),
        padding: AppSpacing.screenPadding,
        child: EmptyState(
          icon: Icons.person_off_outlined,
          message: FriendsStrings.notFriend,
          actions: [
            OutlinedButton(
              onPressed: () => context.go(AppRoutes.friends),
              child: const Text(FriendsStrings.backToFriends),
            ),
          ],
        ),
      );
    } else {
      final shared = [
        for (final e in myEvents)
          if (friend.sharedEventIds.contains(e.event.id)) e.event,
      ];
      // Not a ListView: a short page, every section stays built.
      body = SingleChildScrollView(
        key: const ValueKey('friend-detail'),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.sm,
          AppSpacing.screen,
          AppSpacing.scrollBottom(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: UserAvatar(
                userId: friend.profile.id,
                name: friend.profile.fullName,
                avatarUrl: friend.profile.avatarUrl,
                size: 96,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    friend.profile.fullName,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.headline,
                  ),
                ),
                IconButton(
                  key: const ValueKey('detail-favorite'),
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
                    (repo, me) => repo.toggleFavorite(userId, userId: me),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _ActionTile(
                      key: const ValueKey('detail-message'),
                      icon: Icons.chat_bubble_outline_rounded,
                      label: FriendsStrings.sendMessage,
                      onTap: () => openChatWith(context, ref, userId),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _ActionTile(
                      key: const ValueKey('detail-invite'),
                      icon: Icons.event_available_outlined,
                      label: FriendsStrings.inviteToEvent,
                      onTap: () =>
                          showInviteToEventSheet(context, friend.profile),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _ActionTile(
                      key: const ValueKey('detail-plan'),
                      icon: Icons.add_circle_outline_rounded,
                      label: FriendsStrings.planEvent,
                      onTap: () => _plan(context, ref),
                    ),
                  ),
                ],
              ),
            ),
            SectionTitle(
              FriendsStrings.sharedEvents,
              trailing: Text(
                '${shared.length}',
                style: AppTextStyles.bodySecondary,
              ),
            ),
            if (shared.isEmpty)
              const Text(
                FriendsStrings.noSharedEvents,
                style: AppTextStyles.bodySecondary,
              ),
            for (final e in shared)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: EventCard(
                  key: ValueKey('shared-${e.id}'),
                  event: e,
                  onTap: () => context.push(AppRoutes.event(e.id)),
                ),
              ),
            SectionTitle(
              FriendsStrings.mutualFriends,
              trailing: Text(
                '${friend.mutualFriends.length}',
                style: AppTextStyles.bodySecondary,
              ),
            ),
            if (friend.mutualFriends.isEmpty)
              const Text(
                FriendsStrings.noMutualFriends,
                style: AppTextStyles.bodySecondary,
              ),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: [
                for (final p in friend.mutualFriends)
                  Tooltip(
                    message: p.fullName,
                    child: InkWell(
                      key: ValueKey('mutual-${p.id}'),
                      borderRadius: AppRadii.smallRadius,
                      onTap: () => _openMutual(context, overview.value!, p),
                      child: SizedBox(
                        width: 64,
                        child: Column(
                          children: [
                            UserAvatar(
                              userId: p.id,
                              name: p.fullName,
                              avatarUrl: p.avatarUrl,
                              size: 48,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              p.firstName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.label,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxl),
            OutlinedButton.icon(
              key: const ValueKey('detail-unfriend'),
              onPressed: () => _unfriend(context, ref, friend),
              icon: const Icon(Icons.person_remove_outlined),
              label: const Text(FriendsStrings.unfriend),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton.icon(
              key: const ValueKey('detail-block'),
              onPressed: () => _block(context, ref, friend),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              icon: const Icon(Icons.block_rounded),
              label: const Text(FriendsStrings.block),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(friend?.profile.firstName ?? '')),
      body: FadeSwitcher(child: body),
    );
  }
}

/// A square-ish action: icon above a (wrapping) label, the whole tile
/// tappable, at least 72 dp tall.
class _ActionTile extends StatelessWidget {
  const _ActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.xs,
      vertical: AppSpacing.md,
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: AppColors.accent),
          const SizedBox(height: AppSpacing.xs),
          Text(label, textAlign: TextAlign.center, style: AppTextStyles.label),
        ],
      ),
    ),
  );
}
