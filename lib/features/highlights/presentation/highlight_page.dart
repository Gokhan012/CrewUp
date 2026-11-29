import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/skeleton.dart';
import 'highlights_strings.dart';

/// The frame of an "Öne Çıkanlar" screen: an app bar with [title] and
/// [value] as a list (skeleton while loading, an error card with retry).
/// Opened inside the tabs, so the list ends above the bottom navigation.
class HighlightPage<T> extends StatelessWidget {
  const HighlightPage({
    super.key,
    required this.title,
    required this.value,
    required this.onRetry,
    required this.children,
  });

  final String title;
  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final List<Widget> Function(T data) children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: AsyncValueView<T>(
        value: value,
        errorMessage: HighlightsStrings.loadError,
        onRetry: onRetry,
        loading: const SkeletonList(),
        data: (data) => ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.md,
            AppSpacing.screen,
            AppSpacing.scrollBottom(context),
          ),
          children: children(data),
        ),
      ),
    );
  }
}
