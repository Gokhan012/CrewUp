import '../../../core/widgets/snack.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_text_styles.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/trailing_row.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/friend_repository.dart';
import '../domain/friendship.dart';
import 'friends_providers.dart';
import 'friends_strings.dart';

/// Runs a friend action of the signed-in user; failures become a snack
/// bar with the Turkish message. Returns whether it worked.
Future<bool> runFriendAction(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function(FriendRepository repo, String userId) action, {
  String? success,
}) async {
  final userId = ref.read(currentUserProvider)?.id;
  if (userId == null) return false;
  try {
    await action(ref.read(friendRepositoryProvider), userId);
    if (success != null && context.mounted) showMessage(context, success);
    return true;
  } catch (error) {
    final failure = error is FriendFailure
        ? error
        : UnknownFriendFailure(error);
    if (context.mounted) showMessage(context, FriendsStrings.failure(failure));
    return false;
  }
}

/// White rounded row: avatar, name, a subtitle and actions on the right.
class PersonRow extends StatelessWidget {
  const PersonRow({
    super.key,
    required this.profile,
    required this.subtitle,
    this.trailing = const [],
    this.onTap,
    this.badge,
    this.subtitleMaxLines = 1,
  });

  final PublicProfile profile;
  final String subtitle;
  final List<Widget> trailing;
  final VoidCallback? onTap;
  final Widget? badge;

  /// 2 for longer subtitles (a reason, "3 ortak etkinlik · Son: ...").
  final int subtitleMaxLines;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: Row(
        children: [
          UserAvatar(
            userId: profile.id,
            name: profile.fullName,
            avatarUrl: profile.avatarUrl,
            size: 44,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: TrailingRow(
              main: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.title.copyWith(fontSize: 15),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: subtitleMaxLines,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySecondary,
                    ),
                ],
              ),
              // Buttons keep their size and sit at the right edge; they
              // shrink only on narrow screens / large text.
              trailing: badge == null && trailing.isEmpty
                  ? null
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [?badge, ...trailing],
                    ),
              maxTrailingFraction: 0.55,
              wrapBelow: 230,
            ),
          ),
        ],
      ),
    );
  }
}

/// Section title with an optional trailing widget.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Row(
      children: [
        Expanded(child: Text(text, style: AppTextStyles.title)),
        ?trailing,
      ],
    ),
  );
}
