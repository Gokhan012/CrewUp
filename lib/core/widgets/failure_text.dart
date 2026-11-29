import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_text_styles.dart';
import '../logging/app_logger.dart';

/// A failure message. For an [unknown] failure in a debug build, the last
/// logged error (redacted) follows as a small selectable line; release
/// builds show only the message.
class FailureText extends StatelessWidget {
  const FailureText(this.message, {super.key, required this.unknown});

  final String message;
  final bool unknown;

  @override
  Widget build(BuildContext context) {
    if (!unknown || !kDebugMode) return Text(message);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Text(message), const DebugErrorDetail()],
    );
  }
}

/// [AppLogger.lastErrorSummary] as a selectable line; nothing in release
/// builds or when no error was logged.
class DebugErrorDetail extends StatelessWidget {
  const DebugErrorDetail({super.key});

  @override
  Widget build(BuildContext context) {
    final detail = AppLogger.lastErrorSummary;
    if (!kDebugMode || detail == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: SelectableText(detail, style: AppTextStyles.debugDetail),
    );
  }
}
