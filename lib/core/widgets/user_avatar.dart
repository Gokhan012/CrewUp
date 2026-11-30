import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../turkish_text.dart';

/// The profile photo ([avatarUrl]), or initials on a colored circle while
/// there is none, it is loading or it can't be read. The color is stable
/// per user id.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.userId,
    required this.name,
    this.avatarUrl,
    this.size = 40,
    this.border = false,
    this.strong = false,
    this.photoLabel,
  });

  final String userId;
  final String name;

  /// A local file path (fake mode) or an http(s) URL; see `AppUser`.
  final String? avatarUrl;
  final double size;

  /// White ring, for overlapping avatar stacks.
  final bool border;

  /// Darker colors, so the initials reach 4.5:1 (large avatars).
  final bool strong;

  /// What screen readers say for the photo; without a photo, or without a
  /// label, they read the initials.
  final String? photoLabel;

  static const _colors = [
    AppColors.tileBlue,
    AppColors.tilePurple,
    AppColors.tileGreen,
    AppColors.tileOrange,
  ];

  static const _strongColors = [
    AppColors.tileBlueStrong,
    AppColors.tilePurple,
    AppColors.tileGreenStrong,
    AppColors.tileOrangeStrong,
  ];

  /// The image of an avatar URL; null without one.
  static ImageProvider? imageOf(String? avatarUrl) {
    if (avatarUrl == null || avatarUrl.isEmpty) return null;
    return avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://')
        ? NetworkImage(avatarUrl)
        : FileImage(File(avatarUrl));
  }

  @override
  Widget build(BuildContext context) {
    final colors = strong ? _strongColors : _colors;
    final color = colors[userId.codeUnits.fold(0, (a, b) => a + b) % 4];
    final initials = Center(
      child: Text(
        initialsOf(name),
        maxLines: 1,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.38,
        ),
      ),
    );
    final image = imageOf(avatarUrl);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: border ? Border.all(color: AppColors.card, width: 2) : null,
      ),
      child: image == null
          ? initials
          : Semantics(
              image: true,
              label: photoLabel,
              excludeSemantics: photoLabel != null,
              child: ClipOval(
                child: Image(
                  image: image,
                  fit: BoxFit.cover,
                  width: size,
                  height: size,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                  frameBuilder: (_, child, frame, sync) =>
                      sync || frame != null ? child : initials,
                  errorBuilder: (_, _, _) => initials,
                ),
              ),
            ),
    );
  }
}
