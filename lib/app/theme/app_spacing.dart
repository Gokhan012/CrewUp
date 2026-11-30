import 'package:material_ui/material_ui.dart';

abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  static const double screen = xl;

  static const cardPadding = EdgeInsets.all(14);

  static const screenPadding = EdgeInsets.fromLTRB(screen, md, screen, xxl);

  static double scrollBottom(BuildContext context) =>
      xxl + MediaQuery.paddingOf(context).bottom;
}
