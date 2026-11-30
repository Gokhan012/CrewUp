import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radii.dart';
import '../../app/theme/app_text_styles.dart';

String badgeLabel(int count) => count > 9 ? '9+' : '$count';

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
