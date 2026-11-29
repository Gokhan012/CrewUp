import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radii.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_text_styles.dart';

/// A section title with an optional icon, a count badge or count text, and
/// an optional "see all" style action on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.icon,
    this.badge,
    this.count,
    this.action,
    this.onAction,
    this.large = false,
  });

  final String title;
  final IconData? icon;

  /// Shown as a filled pill after the title; 0 or null hides it.
  final int? badge;

  /// Shown as plain secondary text on the right (e.g. "2", "7 görev").
  final String? count;
  final String? action;
  final VoidCallback? onAction;

  /// Home-style large title (20) instead of the regular one (18).
  final bool large;

  @override
  Widget build(BuildContext context) {
    final badge = this.badge;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: AppColors.accent, size: large ? 26 : 22),
            const SizedBox(width: AppSpacing.sm),
          ],
          // Title (shrinks first) with its badge right after it.
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: large
                        ? AppTextStyles.title.copyWith(fontSize: 20)
                        : AppTextStyles.title,
                  ),
                ),
                if (badge != null && badge > 0) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: AppRadii.pillRadius,
                    ),
                    child: Text(
                      '$badge',
                      style: AppTextStyles.label.copyWith(color: Colors.white),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (count != null) Text(count!, style: AppTextStyles.bodySecondary),
          if (action != null)
            // At most 45% of the row, so a large text scale can't push the
            // title out.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.45,
              ),
              child: TextButton(
                onPressed: onAction,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        action!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.link.copyWith(fontSize: 13),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 18),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
