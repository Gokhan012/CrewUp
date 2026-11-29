import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_text_styles.dart';
import '../core_strings.dart';
import 'app_logger.dart';

/// Debug builds only (route registered under kDebugMode): the recent
/// redacted log lines, with a copy button for pasting them elsewhere.
class DebugLogScreen extends StatelessWidget {
  const DebugLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lines = AppLogger.recent;
    return Scaffold(
      appBar: AppBar(
        title: const Text(CoreStrings.debugLogTitle),
        actions: [
          TextButton(
            onPressed: lines.isEmpty
                ? null
                : () async {
                    await Clipboard.setData(
                      ClipboardData(text: lines.join('\n')),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(CoreStrings.debugLogCopied),
                        ),
                      );
                    }
                  },
            child: const Text(CoreStrings.debugLogCopy),
          ),
        ],
      ),
      body: lines.isEmpty
          ? const Center(child: Text(CoreStrings.debugLogEmpty))
          : SelectionArea(
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: lines.length,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(lines[i], style: AppTextStyles.debugDetail),
                ),
              ),
            ),
    );
  }
}
