import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/clock.dart';
import '../../../core/relative_time.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../domain/friend.dart';
import 'friend_widgets.dart';
import 'friends_providers.dart';
import 'friends_strings.dart';

/// "Engellenenler": the people I blocked, each with "Engeli kaldır"
/// (confirmation). Unblocking does not bring a friendship back.
class BlockedScreen extends ConsumerWidget {
  const BlockedScreen({super.key});

  Future<void> _unblock(
    BuildContext context,
    WidgetRef ref,
    BlockedUser user,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: FriendsStrings.unblockTitle(user.profile.firstName),
      body: FriendsStrings.unblockBody,
      action: FriendsStrings.unblock,
      cancel: FriendsStrings.confirmCancel,
      destructive: false,
    );
    if (!ok || !context.mounted) return;
    await runFriendAction(
      context,
      ref,
      (repo, me) => repo.unblock(user.profile.id, userId: me),
      success: FriendsStrings.unblocked,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(friendsOverviewProvider);
    final now = ref.watch(clockProvider)();
    return Scaffold(
      appBar: AppBar(title: const Text(FriendsStrings.blockedList)),
      body: AsyncValueView(
        value: overview,
        errorMessage: FriendsStrings.loadError,
        onRetry: () => ref.invalidate(friendsOverviewProvider),
        data: (o) => ListView(
          padding: AppSpacing.screenPadding.copyWith(
            bottom: AppSpacing.scrollBottom(context),
          ),
          children: [
            if (o.blocked.isEmpty)
              const EmptyState(
                key: ValueKey('blocked-empty'),
                icon: Icons.verified_user_outlined,
                message: FriendsStrings.noBlocked,
              ),
            for (final b in o.blocked)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: PersonRow(
                  key: ValueKey('blocked-${b.profile.id}'),
                  profile: b.profile,
                  subtitle: FriendsStrings.blockedSince(
                    relativeTime(b.since, now),
                  ),
                  trailing: [
                    OutlinedButton(
                      onPressed: () => _unblock(context, ref, b),
                      child: const Text(FriendsStrings.unblock),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
