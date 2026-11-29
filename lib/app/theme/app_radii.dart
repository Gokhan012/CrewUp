import 'package:material_ui/material_ui.dart';

/// The radius scale: small (12) < tile (16) < card (20) < pill.
abstract final class AppRadii {
  static const double card = 20;
  static const double tile = 16;
  static const double small = 12;

  /// Pill shape for inputs, buttons and chips.
  static const double pill = 999;

  static final cardRadius = BorderRadius.circular(card);
  static final tileRadius = BorderRadius.circular(tile);
  static final smallRadius = BorderRadius.circular(small);
  static final pillRadius = BorderRadius.circular(pill);
}

/// The elevation scale, as soft shadows: [soft] for cards and rows that
/// sit on the background, [small] for small raised pills, [button] for the
/// main gradient buttons, [floating] for the floating bottom navigation.
/// Nothing else casts a shadow. Blurs stay small, so
/// scrolling lists of cards stay cheap to paint.
abstract final class AppShadows {
  static const soft = [
    BoxShadow(color: Color(0x140E1B3D), blurRadius: 14, offset: Offset(0, 5)),
  ];

  static const small = [
    BoxShadow(color: Color(0x290160AF), blurRadius: 8, offset: Offset(0, 3)),
  ];

  static const floating = [
    BoxShadow(color: Color(0x1F0E1B3D), blurRadius: 20, offset: Offset(0, 6)),
  ];

  static const button = [
    BoxShadow(color: Color(0x400160AF), blurRadius: 18, offset: Offset(0, 8)),
  ];
}
