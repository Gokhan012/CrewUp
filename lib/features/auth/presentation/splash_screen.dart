import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_logo.dart';

/// Shown at start while the saved session is restored, so a signed-in
/// user never sees the login screen flash. Still: no spinner.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: AppColors.background,
    body: Center(child: AppLogo(size: 72)),
  );
}
