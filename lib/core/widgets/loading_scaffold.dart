import 'package:material_ui/material_ui.dart';

import 'skeleton.dart';

class LoadingScaffold extends StatelessWidget {
  const LoadingScaffold({super.key, this.title});

  final String? title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: title == null ? null : Text(title!)),
    body: const SkeletonList(),
  );
}
