import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radii.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/section_header.dart';

/// Tiles in one card, with an optional section title above.
class ProfileTileGroup extends StatelessWidget {
  const ProfileTileGroup({super.key, this.title, required this.tiles});

  final String? title;
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) SectionHeader(title: title),
        AppCard(
          padding: EdgeInsets.zero,
          // Only the ripples are clipped; the card's shadow is outside.
          child: Material(
            type: MaterialType.transparency,
            borderRadius: AppRadii.cardRadius,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (i, tile) in tiles.indexed) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      indent: 64,
                      color: AppColors.border,
                    ),
                  tile,
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A row of a [ProfileTileGroup]: icon, label and a chevron. A
/// [destructive] one is red, without the chevron.
class ProfileTile extends StatelessWidget {
  const ProfileTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  /// Ignores taps and shows a spinner.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppColors.errorText : AppColors.accentText;
    return Semantics(
      button: true,
      child: ListTile(
        minTileHeight: 56,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        onTap: busy ? null : onTap,
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: destructive
                ? AppColors.error.withValues(alpha: 0.1)
                : AppColors.accentSoft,
            borderRadius: AppRadii.smallRadius,
          ),
          child: Icon(icon, size: 22, color: color),
        ),
        title: Text(
          label,
          style: AppTextStyles.body.copyWith(
            fontWeight: FontWeight.w600,
            color: destructive ? AppColors.errorText : null,
          ),
        ),
        trailing: busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              )
            : destructive
            ? null
            : const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
      ),
    );
  }
}
