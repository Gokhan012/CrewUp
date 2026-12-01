import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/gradient_button.dart';
import 'auth_providers.dart';
import 'auth_strings.dart';
import 'auth_validators.dart';
import 'widgets/auth_layout.dart';
import 'widgets/auth_text_field.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _submitting = false;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _backToLogin() =>
      context.canPop() ? context.pop() : context.go(AppRoutes.login);

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    ref.read(passwordRecoveryProvider.notifier).done();
    setState(() => _submitting = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .sendPasswordReset(_email.text.trim());
      if (mounted) setState(() => _sent = true);
    } catch (error) {
      if (mounted) showAuthError(context, error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final linkFailed =
        ref.watch(passwordRecoveryProvider) ==
        PasswordRecoveryStatus.linkFailed;
    ref.listen(passwordRecoveryProvider, (_, status) {
      if (status == PasswordRecoveryStatus.linkFailed) {
        setState(() => _sent = false);
      }
    });
    return AuthLayout(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            tooltip: AuthStrings.back,
            icon: const Icon(Icons.arrow_back_rounded),
            color: AppColors.textPrimary,
            onPressed: _backToLogin,
          ),
        ),
        const SizedBox(height: 16),
        if (_sent) ...[
          const Icon(
            Icons.mark_email_read_outlined,
            size: 64,
            color: AppColors.accent,
          ),
          const SizedBox(height: 16),
          const Text(
            AuthStrings.forgotSentTitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.headline,
          ),
          const SizedBox(height: 8),
          const Text(
            AuthStrings.forgotSentBody,
            textAlign: TextAlign.center,
            style: AppTextStyles.body,
          ),
          const SizedBox(height: 28),
          GradientButton(
            label: AuthStrings.backToLogin,
            showArrow: false,
            onPressed: _backToLogin,
          ),
        ] else ...[
          if (linkFailed) ...[
            const AuthNotice(
              AuthStrings.resetLinkFailed,
              key: ValueKey('reset-link-failed'),
              icon: Icons.link_off_rounded,
            ),
            const SizedBox(height: 16),
          ],
          const Text(AuthStrings.forgotTitle, style: AppTextStyles.headline),
          const SizedBox(height: 8),
          const Text(AuthStrings.forgotBody, style: AppTextStyles.body),
          const SizedBox(height: 24),
          Form(
            key: _formKey,
            child: AuthTextField(
              controller: _email,
              hint: AuthStrings.email,
              icon: Icons.mail_outline_rounded,
              validator: AuthValidators.email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.email],
              onSubmitted: (_) => _submit(),
            ),
          ),
          const SizedBox(height: 24),
          GradientButton(
            label: AuthStrings.forgotButton,
            isLoading: _submitting,
            onPressed: _submit,
          ),
        ],
      ],
    );
  }
}
