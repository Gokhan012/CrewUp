import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../motion.dart';

/// Shrinks [child] to 97% while a pointer is down on it (100 ms), as tap
/// feedback on primary cards and buttons. It only listens: taps still go
/// to the child's own InkWell. Nothing moves with reduced motion.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.enabled = true});

  static const pressedScale = 0.97;
  static const duration = Duration(milliseconds: 100);

  final Widget child;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  void _set(bool pressed) {
    if (_pressed != pressed && mounted) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      onPointerDown: (event) {
        if (event.kind != PointerDeviceKind.mouse ||
            event.buttons == kPrimaryButton) {
          _set(true);
        }
      },
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _pressed ? PressScale.pressedScale : 1,
        duration: Motion.duration(context, PressScale.duration),
        curve: _pressed ? Motion.enter : Motion.exit,
        child: widget.child,
      ),
    );
  }
}
