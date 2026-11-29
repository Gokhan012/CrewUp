import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../core_strings.dart';
import 'empty_state.dart';
import 'failure_text.dart';

/// A load failure as a card: title, the Turkish [message] and, with
/// [onRetry], a "Tekrar dene" button. In debug builds the last logged
/// error (redacted) follows the message.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.cloud_off_rounded,
    iconColor: AppColors.error,
    title: CoreStrings.loadErrorTitle,
    message: message,
    actions: [
      const DebugErrorDetail(),
      if (onRetry != null)
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text(CoreStrings.retry),
        ),
    ],
  );
}
