import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/form_label.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/snack.dart';
import '../../auth/domain/auth_failure.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../auth/presentation/auth_strings.dart';
import '../../auth/presentation/auth_validators.dart';
import '../../auth/presentation/widgets/auth_layout.dart';
import '../../auth/presentation/widgets/auth_text_field.dart';
import 'profile_strings.dart';

/// Sets a new password, with the sign-up rules.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  bool _saving = false;

  /// A password the backend refused, and why: shown under the field until
  /// another one is typed.
  (String, AuthFailure)? _refused;

  @override
  void dispose() {
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  String? _validatePassword(String? value) {
    if (_refused case (final password, final failure) when password == value) {
      return AuthStrings.failure(failure);
    }
    return AuthValidators.newPassword(value);
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final password = _password.text;
    setState(() => _saving = true);
    try {
      await ref.read(authRepositoryProvider).changePassword(password);
      if (!mounted) return;
      showMessage(context, ProfileStrings.passwordSaved);
      context.pop();
    } on SessionEnded {
      // The router goes to login, which says why.
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      if (error is WeakPassword || error is SamePassword) {
        _refused = (password, error as AuthFailure);
        _formKey.currentState!.validate();
      } else {
        showAuthError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(ProfileStrings.changePassword)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.xxxl,
            ),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    ProfileStrings.passwordBody,
                    style: AppTextStyles.bodySecondary,
                  ),
                  const FormLabel(ProfileStrings.newPassword),
                  AuthTextField(
                    key: const ValueKey('password-new'),
                    controller: _password,
                    hint: ProfileStrings.newPassword,
                    icon: Icons.lock_outline_rounded,
                    validator: _validatePassword,
                    isPassword: true,
                    autofillHints: const [AutofillHints.newPassword],
                  ),
                  const FormLabel(ProfileStrings.newPasswordRepeat),
                  AuthTextField(
                    key: const ValueKey('password-repeat'),
                    controller: _repeat,
                    hint: ProfileStrings.newPasswordRepeat,
                    icon: Icons.lock_outline_rounded,
                    validator: (value) =>
                        AuthValidators.passwordRepeat(value, _password.text),
                    isPassword: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  GradientButton(
                    key: const ValueKey('password-save'),
                    label: ProfileStrings.passwordSave,
                    showArrow: false,
                    isLoading: _saving,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
