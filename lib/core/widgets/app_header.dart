import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radii.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_text_styles.dart';
import 'count_badge.dart';
import 'press_scale.dart';

class AppHeader extends StatelessWidget {
  const AppHeader({super.key, required this.leading, this.actions = const []});

  AppHeader.title(String title, {Key? key, List<Widget> actions = const []})
    : this(
        key: key,
        leading: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            title,
            maxLines: 1,
            style: AppTextStyles.title.copyWith(fontSize: 20),
          ),
        ),
        actions: actions,
      );

  static const height = 64.0;

  final Widget leading;
  final List<Widget> actions;

  PreferredSizeWidget asAppBar() => PreferredSize(
    preferredSize: const Size.fromHeight(height),
    child: SafeArea(bottom: false, child: this),
  );

  @override
  Widget build(BuildContext context) {
    final endsWithRound =
        actions.isNotEmpty && actions.last is RoundHeaderAction;
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.screen,
        right: AppSpacing.screen - (endsWithRound ? HeaderAction.inset : 0),
      ),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            Expanded(
              child: Align(alignment: Alignment.centerLeft, child: leading),
            ),
            if (actions.isNotEmpty) const SizedBox(width: AppSpacing.sm),
            ...actions,
          ],
        ),
      ),
    );
  }
}

abstract interface class RoundHeaderAction {}

class HeaderAction extends StatelessWidget implements RoundHeaderAction {
  const HeaderAction({
    super.key,
    required this.tooltip,
    required this.onTap,
    this.icon,
    this.child,
    this.badge = 0,
    this.badgeColor = AppColors.primaryBlue,
  }) : assert((icon == null) != (child == null), 'icon or child');

  static const visual = 40.0;
  static const target = 48.0;

  static const inset = (target - visual) / 2;

  final String tooltip;
  final VoidCallback onTap;
  final IconData? icon;

  final Widget? child;
  final int badge;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) {
    final circle = icon == null
        ? SizedBox.square(dimension: visual, child: child)
        : Container(
            width: visual,
            height: visual,
            decoration: const BoxDecoration(
              color: AppColors.card,
              shape: BoxShape.circle,
              boxShadow: AppShadows.soft,
            ),
            child: Icon(icon, size: 22, color: AppColors.textPrimary),
          );
    return Tooltip(
      message: tooltip,
      child: PressScale(
        child: SizedBox.square(
          dimension: target,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              circle,
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onTap,
                  ),
                ),
              ),
              if (badge > 0)
                Positioned(
                  top: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: CountBadge(
                      badge,
                      key: ValueKey('header-badge-$tooltip'),
                      color: badgeColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
