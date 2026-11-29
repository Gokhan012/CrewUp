import 'package:material_ui/material_ui.dart';

import 'skeleton.dart';

/// A whole page while its data loads: the app bar (with [title], so the
/// page doesn't jump when the content arrives) and skeleton rows.
class LoadingScaffold extends StatelessWidget {
  const LoadingScaffold({super.key, this.title});

  final String? title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: title == null ? null : Text(title!)),
    body: const SkeletonList(),
  );
}
