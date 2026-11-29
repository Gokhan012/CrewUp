import 'package:material_ui/material_ui.dart';

import '../motion.dart';

/// Holds every tab's navigator alive (like an IndexedStack, so each tab
/// keeps its state and scroll position) and switches between them with a
/// fade-through: the old tab fades out during the first 35%, then the new
/// one fades and scales in. Instant with reduced motion.
///
/// Every child always sits under the same wrappers, so switching never
/// rebuilds a tab's state; hidden tabs are offstage and their tickers
/// stopped.
class FadeThroughBranches extends StatefulWidget {
  const FadeThroughBranches({
    super.key,
    required this.index,
    required this.children,
  });

  final int index;
  final List<Widget> children;

  @override
  State<FadeThroughBranches> createState() => _FadeThroughBranchesState();
}

class _FadeThroughBranchesState extends State<FadeThroughBranches>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Motion.medium,
    value: 1,
  );
  int? _previous;

  late final Animation<double> _fadeIn = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.35, 1, curve: Motion.enter),
  );
  late final Animation<double> _fadeOut = ReverseAnimation(
    CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.35, curve: Motion.exit),
    ),
  );
  late final Animation<double> _scaleIn = Tween(
    begin: 0.96,
    end: 1.0,
  ).animate(CurvedAnimation(parent: _controller, curve: Motion.enter));

  static const _still = AlwaysStoppedAnimation<double>(1);

  @override
  void didUpdateWidget(FadeThroughBranches oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;
    _previous = oldWidget.index;
    _controller.duration = Motion.duration(context, Motion.medium);
    _controller.forward(from: 0).whenCompleteOrCancel(() {
      if (mounted) setState(() => _previous = null);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final animating = _controller.isAnimating;
        return Stack(
          fit: StackFit.expand,
          children: [
            for (final (i, child) in widget.children.indexed)
              _branch(
                i,
                child,
                active: i == widget.index,
                outgoing: animating && i == _previous,
              ),
          ],
        );
      },
    );
  }

  Widget _branch(
    int i,
    Widget child, {
    required bool active,
    required bool outgoing,
  }) {
    return Offstage(
      key: ValueKey(i),
      offstage: !active && !outgoing,
      child: TickerMode(
        enabled: active,
        child: IgnorePointer(
          ignoring: !active,
          child: FadeTransition(
            opacity: active ? _fadeIn : (outgoing ? _fadeOut : _still),
            child: ScaleTransition(
              scale: active ? _scaleIn : _still,
              child: RepaintBoundary(child: child),
            ),
          ),
        ),
      ),
    );
  }
}
