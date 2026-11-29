import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_spacing.dart';

/// A row of [main] and [trailing]: the trailing part keeps its natural
/// width (capped at [maxTrailingFraction] of the row and scaled down
/// beyond that), and [main] gets all the rest. So titles use the space the
/// trailing part doesn't need, instead of an even split.
///
/// With [wrapBelow], a row narrower than that (in unscaled text units, so
/// large text counts as narrower) puts the trailing part on its own line
/// under [main], right-aligned at full size: buttons stay tappable
/// instead of shrinking.
class TrailingRow extends StatelessWidget {
  const TrailingRow({
    super.key,
    required this.main,
    required this.trailing,
    this.maxTrailingFraction = 0.45,
    this.gap = AppSpacing.sm,
    this.wrapBelow,
  });

  final Widget main;
  final Widget? trailing;
  final double maxTrailingFraction;
  final double gap;
  final double? wrapBelow;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    if (trailing == null) return main;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wrapBelow = this.wrapBelow;
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        if (wrapBelow != null && constraints.maxWidth / textScale < wrapBelow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              main,
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerRight,
                child: FittedBox(fit: BoxFit.scaleDown, child: trailing),
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: main),
            SizedBox(width: gap),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * maxTrailingFraction,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: trailing,
              ),
            ),
          ],
        );
      },
    );
  }
}
