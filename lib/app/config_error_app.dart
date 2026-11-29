import 'package:material_ui/material_ui.dart';

import '../core/core_strings.dart';
import '../core/widgets/empty_state.dart';
import 'theme/app_theme.dart';

/// Shown when only one of SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY is set.
class ConfigErrorApp extends StatelessWidget {
  const ConfigErrorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: CoreStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const Scaffold(
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: EmptyState(
                icon: Icons.error_outline_rounded,
                title: CoreStrings.configErrorTitle,
                message: CoreStrings.configErrorBody,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
