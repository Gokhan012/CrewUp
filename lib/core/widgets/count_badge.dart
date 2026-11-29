import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radii.dart';
import '../../app/theme/app_text_styles.dart';

/// "1".."9", then "9+": badges stay small enough to sit inside their
/// corner.
String badgeLabel(int count) => count > 9 ? '9+' : '$count';

/// Small rounded count badge with a white ring (so it reads on any
/// background); nothing for 0. Its text never scales with the system font
/// (a fixed-size marker).
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key, this.color = AppColors.error});

  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return Container(
      height: 20,
      constraints: const BoxConstraints(minWidth: 20),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppRadii.pillRadius,
        border: Border.all(color: AppColors.card, width: 2),
      ),
      child: Text(
        badgeLabel(count),
        textScaler: TextScaler.noScaling,
        style: AppTextStyles.label.copyWith(
          color: Colors.white,
          fontSize: 10,
          height: 1,
        ),
      ),
    );
  }
}
