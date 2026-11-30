import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_spacing.dart';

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
