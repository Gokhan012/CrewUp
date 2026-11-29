import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../turkish_text.dart';

/// Initials on a colored circle. The color is stable per user id.
/// (Profile photos come with the Supabase step.)
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.userId,
    required this.name,
    this.size = 40,
    this.border = false,
  });

  final String userId;
  final String name;
  final double size;

  /// White ring, for overlapping avatar stacks.
  final bool border;

  static const _colors = [
    AppColors.tileBlue,
    AppColors.tilePurple,
    AppColors.tileGreen,
    AppColors.tileOrange,
  ];

  @override
  Widget build(BuildContext context) {
    final color = _colors[userId.codeUnits.fold(0, (a, b) => a + b) % 4];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: border ? Border.all(color: AppColors.card, width: 2) : null,
      ),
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
  }
}
