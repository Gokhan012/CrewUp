import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_radii.dart';

/// How long one story card (memory stories) stays before moving on.
const storySlideDuration = Duration(seconds: 5);

/// Story-style progress bars: finished segments full, the current one
/// following [progress], the rest empty.
class StoryProgressBars extends StatelessWidget {
  const StoryProgressBars({
    super.key,
    required this.count,
    required this.index,
    required this.progress,
  });

  final int count;
  final int index;
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    // Repaints every frame while the timer runs: kept in its own layer so
    // the card below isn't repainted with it.
    return RepaintBoundary(
      child: Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: ClipRRect(
                borderRadius: AppRadii.pillRadius,
                child: i == index
                    ? AnimatedBuilder(
                        animation: progress,
                        builder: (_, _) => _Bar(value: progress.value),
                      )
                    : _Bar(value: i < index ? 1 : 0),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: value,
    minHeight: 3,
    color: Colors.white,
    backgroundColor: Colors.white.withValues(alpha: 0.3),
  );
}

/// Story gestures over [child]: tap on the left third goes back, anywhere
/// else forward; long-press pauses until released; swipe down closes.
class StoryGestureLayer extends StatelessWidget {
  const StoryGestureLayer({
    super.key,
    required this.onPrevious,
    required this.onNext,
    required this.onPause,
    required this.onResume,
    required this.onClose,
    required this.child,
  });

  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) =>
            details.localPosition.dx < constraints.maxWidth / 3
            ? onPrevious()
            : onNext(),
        onLongPressStart: (_) => onPause(),
        onLongPressEnd: (_) => onResume(),
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 300) onClose();
        },
        child: child,
      ),
    );
  }
}
