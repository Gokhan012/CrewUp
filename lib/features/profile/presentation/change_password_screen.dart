import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/snack.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../auth/presentation/widgets/new_password_form.dart';
import 'profile_strings.dart';

class ChangePasswordScreen extends ConsumerWidget {
  const ChangePasswordScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text(ProfileStrings.changePassword)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.sm,
            AppSpacing.screen,
            AppSpacing.xxxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                ProfileStrings.passwordBody,
                style: AppTextStyles.bodySecondary,
              ),
              NewPasswordForm(
                action: ProfileStrings.passwordSave,
                onSubmit: (password) =>
                    ref.read(authRepositoryProvider).changePassword(password),
                onSaved: () {
                  showMessage(context, ProfileStrings.passwordSaved);
                  context.pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
