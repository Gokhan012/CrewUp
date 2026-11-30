import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_radii.dart';
import '../../app/theme/app_text_styles.dart';
import '../core_strings.dart';

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 56, this.singleLine = false});

  final double size;
  final bool singleLine;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: AppRadii.tileRadius,
            boxShadow: AppShadows.soft,
          ),
          child: ClipRRect(
            borderRadius: AppRadii.tileRadius,
            child: Image.asset(
              'assets/images/app_logo.png',
              width: size,
              height: size,
              excludeFromSemantics: true,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
        SizedBox(width: singleLine ? 10 : 12),
        Flexible(
          child: singleLine
              ? const _OneLineName()
              : Text(
                  CoreStrings.appNameTwoLines,
                  style: AppTextStyles.brand.copyWith(fontSize: size * 0.4),
                ),
        ),
      ],
    );
  }
}

class _OneLineName extends StatelessWidget {
  const _OneLineName();

  static const maxSize = 17.0;
  static const minSize = 13.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final painter = TextPainter(
          text: TextSpan(
            text: CoreStrings.appName,
            style: AppTextStyles.brand.copyWith(fontSize: maxSize),
          ),
          maxLines: 1,
          textScaler: scaler,
          textDirection: TextDirection.ltr,
        )..layout();
        final width = painter.width;
        painter.dispose();
        final size = width <= constraints.maxWidth
            ? maxSize
            : (maxSize * constraints.maxWidth / width).clamp(minSize, maxSize);
        return Text(
          CoreStrings.appName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.brand.copyWith(fontSize: size.floorToDouble()),
        );
      },
    );
  }
}
