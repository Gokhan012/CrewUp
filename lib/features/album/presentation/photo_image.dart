import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../domain/photo.dart';

/// Shows a photo: a picked file, or an original abstract drawing for the
/// fake's generated seed photos (never a copied image).
class PhotoImage extends StatelessWidget {
  const PhotoImage({super.key, required this.photo, this.thumbnail = false});

  final Photo photo;

  /// Decode small (grids, strips, story cards).
  final bool thumbnail;

  @override
  Widget build(BuildContext context) {
    final seed = photo.generatedSeed;
    if (seed != null) return GeneratedPhoto(seed: seed);
    return Image.file(
      File(photo.source),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: thumbnail ? 400 : null,
      gaplessPlayback: true,
      // A missing file (e.g. after a restart) gets a drawing instead.
      errorBuilder: (_, _, _) =>
          GeneratedPhoto(seed: photo.source.hashCode.abs()),
    );
  }
}

/// Abstract landscape painted from [seed]: gradient sky, a sun, layered
/// hills and sometimes confetti, all in the theme colors.
class GeneratedPhoto extends StatelessWidget {
  const GeneratedPhoto({super.key, required this.seed});

  final int seed;

  @override
  Widget build(BuildContext context) =>
      SizedBox.expand(child: CustomPaint(painter: _GeneratedPainter(seed)));
}

class _GeneratedPainter extends CustomPainter {
  _GeneratedPainter(this.seed);

  final int seed;

  static const _skies = [
    [AppColors.primaryBlue, AppColors.tileBlue, AppColors.tileOrange],
    [AppColors.tilePurple, AppColors.tileOrange, AppColors.illustrationSun],
    [AppColors.viewerBackground, AppColors.tilePurple, AppColors.tileOrange],
    [AppColors.accent, AppColors.illustrationFar, AppColors.background],
    [AppColors.viewerBackground, AppColors.primaryBlue, AppColors.tileBlue],
  ];

  static const _hills = [
    [
      AppColors.illustrationMid,
      AppColors.illustrationNear,
      AppColors.illustrationGround,
    ],
    [
      AppColors.tileGreen,
      AppColors.illustrationTrees,
      AppColors.illustrationGround,
    ],
    [AppColors.tilePurple, AppColors.primaryBlue, AppColors.viewerBackground],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(seed);
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    final sky = _skies[random.nextInt(_skies.length)];
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sky,
        ).createShader(rect),
    );

    // Sun with a glow.
    final sun = Offset(
      w * (0.2 + random.nextDouble() * 0.6),
      h * (0.3 + random.nextDouble() * 0.25),
    );
    final radius = min(w, h) * (0.06 + random.nextDouble() * 0.06);
    canvas.drawCircle(
      sun,
      radius * 3,
      Paint()..color = Colors.white.withValues(alpha: 0.12),
    );
    canvas.drawCircle(
      sun,
      radius,
      Paint()..color = Colors.white.withValues(alpha: 0.9),
    );

    // Three hill layers, back to front.
    final hills = _hills[random.nextInt(_hills.length)];
    for (var layer = 0; layer < 3; layer++) {
      final base = h * (0.58 + layer * 0.12);
      final path = Path()..moveTo(0, base);
      var x = 0.0;
      while (x < w) {
        final step = w * (0.2 + random.nextDouble() * 0.25);
        final peak = base - h * (0.04 + random.nextDouble() * 0.12);
        path.quadraticBezierTo(x + step / 2, peak, x + step, base);
        x += step;
      }
      path
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(path, Paint()..color = hills[layer]);
    }

    // Party confetti on some seeds.
    if (random.nextInt(3) == 0) {
      const colors = [
        AppColors.tileOrange,
        AppColors.tileGreen,
        AppColors.tileBlue,
        Colors.white,
      ];
      for (var i = 0; i < 40; i++) {
        canvas.drawCircle(
          Offset(random.nextDouble() * w, random.nextDouble() * h * 0.6),
          1.5 + random.nextDouble() * 2.5,
          Paint()..color = colors[random.nextInt(colors.length)],
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GeneratedPainter oldDelegate) => oldDelegate.seed != seed;
}
