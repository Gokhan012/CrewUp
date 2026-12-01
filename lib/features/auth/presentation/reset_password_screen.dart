import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/snack.dart';
import 'auth_providers.dart';
import 'auth_strings.dart';
import 'widgets/auth_layout.dart';
import 'widgets/new_password_form.dart';

class ResetPasswordScreen extends ConsumerWidget {
  const ResetPasswordScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AuthLayout(
      children: [
        const Align(alignment: Alignment.centerLeft, child: AppLogo()),
        const SizedBox(height: 24),
        const Text(AuthStrings.resetTitle, style: AppTextStyles.headline),
        const SizedBox(height: 8),
        const Text(AuthStrings.resetBody, style: AppTextStyles.body),
        NewPasswordForm(
          action: AuthStrings.resetButton,
          onSubmit: (password) =>
              ref.read(authRepositoryProvider).resetPassword(password),
          onSaved: () {
            showMessage(context, AuthStrings.resetDone);
            ref.read(passwordRecoveryProvider.notifier).done();
          },
        ),
        const SizedBox(height: 8),
        TextButton(
          key: const ValueKey('reset-cancel'),
          onPressed: ref.read(currentUserProvider.notifier).signOut,
          child: const Text(AuthStrings.resetCancel),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
