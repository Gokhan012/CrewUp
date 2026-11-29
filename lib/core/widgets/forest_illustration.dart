import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';

/// Original vector drawing of a sun, layered mountains and pine trees, used
/// at the bottom of the auth screens.
class ForestIllustration extends StatelessWidget {
  const ForestIllustration({super.key, this.height = 170});

  final double height;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: const CustomPaint(painter: _ForestPainter()),
      ),
    );
  }
}

class _ForestPainter extends CustomPainter {
  const _ForestPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()..isAntiAlias = true;

    // Sun with a soft glow.
    final sunCenter = Offset(w * 0.62, h * 0.42);
    paint.shader = RadialGradient(
      colors: [
        AppColors.illustrationSun,
        AppColors.illustrationSun.withValues(alpha: 0),
      ],
    ).createShader(Rect.fromCircle(center: sunCenter, radius: h * 0.55));
    canvas.drawCircle(sunCenter, h * 0.55, paint);
    paint.shader = null;
    paint.color = AppColors.illustrationSun;
    canvas.drawCircle(sunCenter, h * 0.3, paint);

    // Mountain ranges, far to near.
    _ridge(canvas, size, AppColors.illustrationFar, const [
      0.0,
      0.55,
      0.12,
      0.35,
      0.3,
      0.5,
      0.48,
      0.3,
      0.7,
      0.5,
      0.88,
      0.38,
      1.0,
      0.5,
    ]);
    _ridge(canvas, size, AppColors.illustrationMid, const [
      0.0,
      0.62,
      0.18,
      0.5,
      0.36,
      0.66,
      0.55,
      0.52,
      0.78,
      0.68,
      1.0,
      0.56,
    ]);
    _ridge(canvas, size, AppColors.illustrationNear, const [
      0.0,
      0.76,
      0.25,
      0.68,
      0.5,
      0.8,
      0.75,
      0.7,
      1.0,
      0.78,
    ]);

    // Pine trees on both sides.
    paint.color = AppColors.illustrationTrees;
    const trees = [
      // x, base y, height (fractions of the size)
      [0.04, 0.9, 0.62], [0.11, 0.92, 0.85], [0.18, 0.95, 0.5],
      [0.26, 0.98, 0.35], [0.74, 0.98, 0.32], [0.8, 0.95, 0.5],
      [0.87, 0.92, 0.88], [0.94, 0.9, 0.62], [0.99, 0.93, 0.45],
    ];
    for (final t in trees) {
      _pine(canvas, paint, Offset(w * t[0], h * t[1]), h * t[2]);
    }

    // Ground.
    paint.color = AppColors.illustrationGround;
    final ground = Path()
      ..moveTo(0, h * 0.9)
      ..quadraticBezierTo(w * 0.5, h * 0.8, w, h * 0.9)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(ground, paint);
  }

  /// Draws a filled ridge through the given (x, y) fraction pairs.
  void _ridge(Canvas canvas, Size size, Color color, List<double> points) {
    final path = Path()..moveTo(0, size.height);
    for (var i = 0; i < points.length; i += 2) {
      path.lineTo(points[i] * size.width, points[i + 1] * size.height);
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  /// A pine tree made of three stacked triangles and a trunk.
  void _pine(Canvas canvas, Paint paint, Offset base, double height) {
    final width = height * 0.42;
    canvas.drawRect(
      Rect.fromLTWH(
        base.dx - width * 0.06,
        base.dy - height * 0.12,
        width * 0.12,
        height * 0.12,
      ),
      paint,
    );
    for (var i = 0; i < 3; i++) {
      final bottom = base.dy - height * (0.1 + i * 0.26);
      final top = bottom - height * 0.42;
      final half = width * (0.5 - i * 0.12);
      final path = Path()
        ..moveTo(base.dx, top)
        ..lineTo(base.dx + half, bottom)
        ..lineTo(base.dx - half, bottom)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
