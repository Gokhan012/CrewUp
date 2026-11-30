import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/routes.dart';
import '../../../../core/widgets/app_header.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../profile_strings.dart';

/// The signed-in user's avatar in the header of every tab; opens the
/// profile.
class ProfileAction extends ConsumerWidget implements RoundHeaderAction {
  const ProfileAction({super.key, this.avatarKey});

  /// Key of the avatar itself.
  final Key? avatarKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const SizedBox.square(dimension: HeaderAction.target);
    }
    return HeaderAction(
      key: const ValueKey('header-account'),
      tooltip: ProfileStrings.title,
      onTap: () => context.push(AppRoutes.profile),
      child: UserAvatar(
        key: avatarKey,
        userId: user.id,
        name: user.fullName,
        avatarUrl: user.avatarUrl,
        size: HeaderAction.visual,
      ),
    );
  }
}
