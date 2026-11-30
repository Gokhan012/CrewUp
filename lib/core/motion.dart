import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

abstract final class Motion {
  static const short = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 250);
  static const long = Duration(milliseconds: 400);

  static const enter = Curves.easeOutCubic;

  static const exit = Curves.easeInCubic;

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration duration(BuildContext context, Duration value) =>
      reduced(context) ? Duration.zero : value;
}

enum PageMotion { push, fadeThrough, modal }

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
