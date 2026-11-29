import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_spacing.dart';
import 'empty_state.dart';
import 'error_state.dart';

/// A whole page that only shows a message under an app bar with [title]:
/// an [EmptyState] (e.g. "not found"), or with [onRetry] an [ErrorState]
/// for a load failure.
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

  /// Set for load failures: the message becomes an error with "Tekrar dene".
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
