import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radii.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_text_styles.dart';
import 'count_badge.dart';
import 'press_scale.dart';

/// The header of the tab roots (home, Etkinlikler, Oluştur, Arkadaşlar):
/// [leading] (the logo or the tab title) takes the free width, [actions]
/// sit on the right. The visible content keeps the same screen padding on
/// both sides: the round actions' 48 dp tap targets reach 4 dp into the
/// right padding, so their 40 dp circles line up with it.
class AppHeader extends StatelessWidget {
  const AppHeader({super.key, required this.leading, this.actions = const []});

  /// A tab title as [leading]: one line, ellipsis.
  AppHeader.title(String title, {Key? key, List<Widget> actions = const []})
    : this(
        key: key,
        // One line; shrinks a little on narrow screens instead of being
        // cut.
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

  /// As a Scaffold app bar: below the status bar, on the page background.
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

/// Marks an action that draws a [HeaderAction] (or is one): its circle
/// lines up with the screen padding when it is the last one.
abstract interface class RoundHeaderAction {}

/// A round header action: a 40 dp white circle with a soft shadow (or
/// [child] such as the avatar, without the circle) inside a 48 dp tap
/// target, so neighbours have an 8 dp visual gap. The shadow and the
/// [badge] are painted outside any clip.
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

  /// How far the tap target reaches beyond the circle on each side.
  static const inset = (target - visual) / 2;

  final String tooltip;
  final VoidCallback onTap;
  final IconData? icon;

  /// Drawn as is (e.g. a 40 dp avatar), without the white circle.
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
              // The ripple above the circle, in the full tap target.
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
