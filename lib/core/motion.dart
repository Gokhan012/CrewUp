import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Motion constants of the app. Everything animated uses these, and
/// [Motion.duration] turns them off when the system asks for reduced
/// motion (MediaQuery.disableAnimations).
abstract final class Motion {
  static const short = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 250);
  static const long = Duration(milliseconds: 400);

  /// Things that appear.
  static const enter = Curves.easeOutCubic;

  /// Things that go away.
  static const exit = Curves.easeInCubic;

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [value], or zero with reduced motion.
  static Duration duration(BuildContext context, Duration value) =>
      reduced(context) ? Duration.zero : value;
}

/// How a page enters.
enum PageMotion {
  /// Shared-axis style: fade with a slight slide from the right, while the
  /// page below moves a little to the left (pushed screens).
  push,

  /// Fade out, then fade and scale in (top-level tab switches).
  fadeThrough,

  /// Slide up from the bottom (create event, story viewers).
  modal,
}

/// The one page type every route in the router uses.
class MotionPage<T> extends CustomTransitionPage<T> {
  MotionPage({
    required super.key,
    required this.motion,
    required bool reduced,
    required super.child,
  }) : super(
         transitionDuration: reduced ? Duration.zero : _durationOf(motion),
         reverseTransitionDuration: reduced
             ? Duration.zero
             : _durationOf(motion),
         transitionsBuilder: (_, animation, secondaryAnimation, child) =>
             _transition(motion, animation, secondaryAnimation, child),
       );

  final PageMotion motion;

  /// How far a page below a pushed one moves left (fraction of its width).
  static const coveredShift = 0.04;

  static Duration _durationOf(PageMotion motion) =>
      motion == PageMotion.modal ? Motion.long : Motion.medium;

  static Widget _transition(
    PageMotion motion,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Motion.enter,
      reverseCurve: Motion.exit,
    );
    // The same page while another page is pushed on top of it: it slides
    // a little to the left, and back on pop (the reverse of the push), so
    // it doesn't just sit still underneath. Only page routes drive this
    // (not sheets or dialogs). Modal pages stay put below others.
    if (motion != PageMotion.modal) {
      child = SlideTransition(
        position: Tween(begin: Offset.zero, end: const Offset(-coveredShift, 0))
            .animate(
              CurvedAnimation(
                parent: secondaryAnimation,
                curve: Motion.enter,
                reverseCurve: Motion.exit,
              ),
            ),
        child: child,
      );
    }
    return switch (motion) {
      PageMotion.push => FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0.06, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      ),
      PageMotion.fadeThrough => FadeTransition(
        // The incoming page waits for the first 35% (the outgoing one
        // fades out meanwhile), then fades and scales in.
        opacity: CurvedAnimation(
          parent: animation,
          curve: const Interval(0.35, 1, curve: Motion.enter),
          reverseCurve: const Interval(0, 0.65, curve: Motion.exit),
        ),
        child: ScaleTransition(
          scale: Tween(begin: 0.96, end: 1.0).animate(curved),
          child: child,
        ),
      ),
      PageMotion.modal => SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    };
  }
}

/// A [GoRoute.pageBuilder] wrapping [build] in a [MotionPage].
Page<void> Function(BuildContext, GoRouterState) motionPage(
  Widget Function(GoRouterState state) build, {
  PageMotion motion = PageMotion.push,
}) =>
    (context, state) => MotionPage<void>(
      key: state.pageKey,
      motion: motion,
      reduced: Motion.reduced(context),
      child: build(state),
    );
