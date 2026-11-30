import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_spacing.dart';
import 'error_state.dart';
import 'fade_switcher.dart';
import 'skeleton.dart';

class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({
    super.key,
    required this.value,
    required this.data,
    required this.errorMessage,
    this.onRetry,
    this.loading,
    this.errorPadding = AppSpacing.screenPadding,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final String errorMessage;
  final VoidCallback? onRetry;

  final Widget? loading;
  final EdgeInsetsGeometry errorPadding;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final Widget child;
    if (value.hasError && !value.hasValue) {
      child = Padding(
        key: const ValueKey('error'),
        padding: errorPadding,
        child: Align(
          alignment: Alignment.topCenter,
          child: ErrorState(message: errorMessage, onRetry: onRetry),
        ),
      );
    } else if (value.hasValue) {
      child = KeyedSubtree(
        key: const ValueKey('data'),
        child: data(value.requireValue),
      );
    } else {
      child = KeyedSubtree(
        key: const ValueKey('loading'),
        child: loading ?? const SkeletonList(),
      );
    }
    return FadeSwitcher(child: child);
  }
}
