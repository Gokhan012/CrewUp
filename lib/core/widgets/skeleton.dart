import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radii.dart';
import '../../app/theme/app_spacing.dart';
import '../core_strings.dart';
import '../motion.dart';

/// Placeholder shapes shown while a list loads, instead of a bare spinner.
/// They pulse gently a few times (simple opacity, no shimmer) and then
/// stay still, so no animation runs forever; static with reduced motion.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.child});

  /// How many fade-out/fade-in halves the pulse runs before it stops.
  static const pulses = 6;
  static const pulseDuration = Duration(milliseconds: 700);

  final Widget child;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Skeleton.pulseDuration,
  );
  int _halves = 0;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (!status.isAnimating && ++_halves < Skeleton.pulses) {
        status == AnimationStatus.completed
            ? _controller.reverse()
            : _controller.forward();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!Motion.reduced(context) && _halves == 0 && !_controller.isAnimating) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: CoreStrings.loading,
    child: ExcludeSemantics(
      child: FadeTransition(
        opacity: Tween(begin: 1.0, end: 0.5).animate(
          CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
        ),
        child: widget.child,
      ),
    ),
  );
}

/// One grey placeholder block.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, required this.height, this.radius});

  final double? width;
  final double height;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: AppColors.skeleton,
      borderRadius: radius ?? AppRadii.smallRadius,
    ),
  );
}

/// [count] card-shaped placeholders (a square, two text lines), the shape
/// of the app's list rows.
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.count = 4,
    this.padding = AppSpacing.screenPadding,
    this.shrinkWrap = false,
  });

  final int count;
  final EdgeInsetsGeometry padding;

  /// Inside another scrolling column (e.g. a home section).
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (var i = 0; i < count; i++) ...[
        if (i > 0) const SizedBox(height: AppSpacing.md),
        const _SkeletonRow(),
      ],
    ];
    return Skeleton(
      child: shrinkWrap
          ? Padding(
              padding: padding,
              child: Column(children: rows),
            )
          : ListView(
              padding: padding,
              physics: const NeverScrollableScrollPhysics(),
              children: rows,
            ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) => Container(
    padding: AppSpacing.cardPadding,
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: AppRadii.cardRadius,
    ),
    child: Row(
      children: [
        SkeletonBox(width: 56, height: 56, radius: AppRadii.tileRadius),
        const SizedBox(width: AppSpacing.md),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FractionallySizedBox(
                widthFactor: 0.7,
                child: SkeletonBox(height: 14),
              ),
              SizedBox(height: AppSpacing.sm),
              FractionallySizedBox(
                widthFactor: 0.45,
                child: SkeletonBox(height: 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
