import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_text_styles.dart';
import 'app_sheet.dart';

/// A sheet with a longer text: the legal texts, a short explanation.
Future<void> showTextSheet(
  BuildContext context, {
  required String title,
  required String body,
}) => showAppSheet<void>(
  context: context,
  builder: (context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.75,
    ),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.headline),
          const SizedBox(height: 12),
          Text(body, style: AppTextStyles.body),
        ],
      ),
    ),
  ),
);
