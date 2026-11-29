import 'package:material_ui/material_ui.dart';

import '../motion.dart';

/// Cross-fades between states (loading, empty, content). Give each state's
/// child a distinct key. Instant with reduced motion.
class FadeSwitcher extends StatelessWidget {
  const FadeSwitcher({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.duration(context, Motion.medium),
    switchInCurve: Motion.enter,
    switchOutCurve: Motion.exit,
    // Top-aligned so short states (empty cards) don't jump to the center.
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      children: [...previous, ?current],
    ),
    child: child,
  );
}
