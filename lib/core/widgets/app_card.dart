import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radii.dart';
import '../../app/theme/app_spacing.dart';
import 'press_scale.dart';

/// The app's rounded card (white by default) with the soft shadow. With
/// [onTap] it gets a ripple clipped to its corners and the press-scale
/// feedback.
///
/// The one place for "a shadowed card with a ripple": the shadow is drawn
/// by a DecoratedBox OUTSIDE the clipping Material, which clips only the
/// ripple and the content. Never draw a card's shadow with an `Ink`
/// decoration or inside a Material/ClipRRect: the ink layer and clips cut
/// the shadow at the card's rectangle (test/lint/shadow_clip_test.dart).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = AppSpacing.cardPadding,
    this.color = AppColors.card,
    this.gradient,
    this.borderRadius,
    this.border,
    this.shadow = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color color;

  /// Instead of [color] (e.g. the memory stories card).
  final Gradient? gradient;

  /// Defaults to the card radius.
  final BorderRadius? borderRadius;
  final BoxBorder? border;

  /// Off for cards on a colored surface, where a shadow would look muddy.
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? AppRadii.cardRadius;
    final decoration = BoxDecoration(
      color: gradient == null ? color : null,
      gradient: gradient,
      borderRadius: radius,
      boxShadow: shadow ? AppShadows.soft : null,
      border: border,
    );
    if (onTap == null) {
      return Container(decoration: decoration, padding: padding, child: child);
    }
    return PressScale(
      child: DecoratedBox(
        decoration: decoration,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}
