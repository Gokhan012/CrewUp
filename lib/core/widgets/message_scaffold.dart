import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_spacing.dart';
import 'empty_state.dart';
import 'error_state.dart';

class MessageScaffold extends StatelessWidget {
  const MessageScaffold({
    super.key,
    required this.title,
    required this.icon,
    this.heading,
    required this.message,
    this.onRetry,
  });

  final String title;
  final IconData icon;
  final String? heading;
  final String message;

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: Padding(
      padding: AppSpacing.screenPadding,
      child: onRetry != null
          ? ErrorState(message: message, onRetry: onRetry)
          : EmptyState(icon: icon, title: heading, message: message),
    ),
  );
}
