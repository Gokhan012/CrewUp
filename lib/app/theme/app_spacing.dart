import 'package:material_ui/material_ui.dart';

/// The spacing scale (logical pixels). Paddings and gaps use these values
/// instead of ad-hoc numbers.
abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Left/right padding of every screen's content.
  static const double screen = xl;

  /// Inner padding of cards.
  static const cardPadding = EdgeInsets.all(14);

  /// Content padding of a scrolling screen.
  static const screenPadding = EdgeInsets.fromLTRB(screen, md, screen, xxl);

  /// Bottom padding of a scrolling page: [xxl] plus the page's bottom
  /// inset. Inside the tabs that inset is the floating bottom navigation
  /// (the shell's Scaffold reports its height), elsewhere the system's
  /// gesture area; so the last item always ends above them.
  static double scrollBottom(BuildContext context) =>
      xxl + MediaQuery.paddingOf(context).bottom;
}
