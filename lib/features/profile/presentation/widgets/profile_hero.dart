import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radii.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/capabilities.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/domain/app_user.dart';
import '../../../friends/presentation/friend_code.dart';
import '../profile_strings.dart';

/// The gradient band on top of the profile: avatar, name, e-mail,
/// "Profili düzenle" and (with friends) the personal friend code. It
/// continues the app bar's gradient.
class ProfileHero extends ConsumerWidget {
  const ProfileHero({super.key, required this.user});

  static const avatarSize = 96.0;

  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final can = ref.watch(capabilitiesProvider);
    return Container(
      key: const ValueKey('profile-hero'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.sm,
        AppSpacing.screen,
        AppSpacing.xxl,
      ),
      decoration: const BoxDecoration(
        gradient: AppGradients.primaryStrong,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(AppRadii.card),
        ),
      ),
      child: Column(
        children: [
          RingedAvatar(user: user, avatarUrl: user.avatarUrl, size: avatarSize),
          const SizedBox(height: AppSpacing.md),
          Text(
            user.fullName,
            key: const ValueKey('profile-name'),
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.headline.copyWith(
              color: Colors.white,
              fontSize: 22,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            user.email,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySecondary.copyWith(
              color: AppColors.accentSoft,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            key: const ValueKey('profile-edit'),
            onPressed: () => context.push(AppRoutes.editProfile),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.card,
              foregroundColor: AppColors.primaryBlue,
              minimumSize: const Size(48, 48),
              shape: const StadiumBorder(),
              textStyle: AppTextStyles.body.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            icon: const Icon(Icons.edit_outlined, size: 20),
            label: const Text(ProfileStrings.edit),
          ),
          if (can.friends) ...[
            const SizedBox(height: AppSpacing.lg),
            Container(
              key: const ValueKey('profile-friend-code'),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.xs,
                AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                // Darkens the band, so white text only gains contrast.
                color: Colors.black.withValues(alpha: 0.16),
                borderRadius: AppRadii.tileRadius,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ProfileStrings.friendCode,
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.accentSoft,
                    ),
                  ),
                  const FriendCodeRow(
                    color: Colors.white,
                    iconColor: Colors.white,
                    fontSize: 20,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A large avatar with a white ring; [size] includes the ring.
class RingedAvatar extends StatelessWidget {
  const RingedAvatar({
    super.key,
    required this.user,
    required this.avatarUrl,
    required this.size,
  });

  static const _ring = 4.0;

  final AppUser user;

  /// Not always the user's own: the edit screen previews a new photo.
  final String? avatarUrl;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(_ring),
    decoration: const BoxDecoration(
      color: AppColors.card,
      shape: BoxShape.circle,
    ),
    child: UserAvatar(
      userId: user.id,
      name: user.fullName,
      avatarUrl: avatarUrl,
      size: size - 2 * _ring,
      strong: true,
      photoLabel: ProfileStrings.photoLabel,
    ),
  );
}
