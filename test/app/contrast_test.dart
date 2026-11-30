import 'dart:math';

import 'package:etkinlik_organizatoru/app/theme/app_colors.dart';
import 'package:etkinlik_organizatoru/app/theme/app_text_styles.dart';
import 'package:etkinlik_organizatoru/app/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

/// WCAG 2.x relative luminance.
double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

/// WCAG contrast ratio of two opaque colors (1 to 21).
double contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

const _aa = 4.5;

void main() {
  test('the WCAG formula matches known values', () {
    expect(contrast(Colors.black, Colors.white), closeTo(21, 0.01));
    expect(
      contrast(const Color(0xFF767676), Colors.white),
      closeTo(4.54, 0.01),
    );
  });

  testWidgets('white text on every "Öne Çıkanlar" tile reaches 4.5:1', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    const ids = ['calendar', 'tasks', 'balances', 'polls', 'memories'];
    for (final id in ids) {
      final material = tester.widget<Material>(
        find
            .descendant(
              of: find.byKey(ValueKey('highlight-$id')),
              matching: find.byType(Material),
            )
            .first,
      );
      final ratio = contrast(material.color!, Colors.white);
      expect(ratio, greaterThanOrEqualTo(_aa), reason: '$id: $ratio');
    }
  });

  test('link text and text buttons on white reach 4.5:1', () {
    expect(
      contrast(AppTextStyles.link.color!, Colors.white),
      greaterThanOrEqualTo(_aa),
    );
    final buttonColor = AppTheme.light().textButtonTheme.style!.foregroundColor!
        .resolve(<WidgetState>{});
    expect(contrast(buttonColor!, Colors.white), greaterThanOrEqualTo(_aa));
    // The stronger tile tokens themselves.
    for (final color in const [
      AppColors.tileBlueStrong,
      AppColors.tileGreenStrong,
      AppColors.tileOrangeStrong,
      AppColors.tilePurple,
      AppColors.primaryBlue,
      AppColors.accentText,
    ]) {
      expect(contrast(color, Colors.white), greaterThanOrEqualTo(_aa));
    }
  });

  test('text on the profile band reaches 4.5:1 everywhere', () {
    final colors = AppGradients.primaryStrong.colors;
    for (var i = 0; i <= 20; i++) {
      final band = Color.lerp(colors.first, colors.last, i / 20)!;
      // The friend code box darkens the band.
      final box = Color.alphaBlend(Colors.black.withValues(alpha: 0.16), band);
      for (final background in [band, box]) {
        for (final text in const [Colors.white, AppColors.accentSoft]) {
          expect(
            contrast(background, text),
            greaterThanOrEqualTo(_aa),
            reason: '$i $text',
          );
        }
      }
    }
    // "Profili düzenle" on its white pill.
    expect(
      contrast(AppColors.primaryBlue, AppColors.card),
      greaterThanOrEqualTo(_aa),
    );
  });

  test('error text reaches 4.5:1 on the page, on cards and on dialogs', () {
    for (final background in [
      AppColors.background,
      AppColors.card,
      AppTheme.light().colorScheme.surfaceContainerHigh,
    ]) {
      expect(
        contrast(AppColors.errorText, background),
        greaterThanOrEqualTo(_aa),
      );
    }
  });
}
