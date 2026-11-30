import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_text_styles.dart';
import '../core_strings.dart';

/// Placeholder for sections that are not built yet.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.title, this.appBar});

  final String title;

  /// Instead of a plain app bar with [title] (the tabs' header).
  final PreferredSizeWidget? appBar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar ?? AppBar(title: Text(title)),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.hourglass_empty_rounded,
                size: 56,
                color: AppColors.accent,
              ),
              SizedBox(height: 16),
              Text(CoreStrings.comingSoon, style: AppTextStyles.headline),
              SizedBox(height: 8),
              Text(
                CoreStrings.comingSoonBody,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
