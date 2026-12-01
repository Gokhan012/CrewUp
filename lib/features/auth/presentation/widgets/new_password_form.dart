import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/form_label.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../domain/auth_failure.dart';
import '../auth_strings.dart';
import '../auth_validators.dart';
import 'auth_layout.dart';
import 'auth_text_field.dart';

class NewPasswordForm extends StatefulWidget {
  const NewPasswordForm({
    super.key,
    required this.action,
    required this.onSubmit,
    required this.onSaved,
  });

  final String action;
  final Future<void> Function(String password) onSubmit;
  final VoidCallback onSaved;

  @override
  State<NewPasswordForm> createState() => _NewPasswordFormState();
}

class _NewPasswordFormState extends State<NewPasswordForm> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  bool _saving = false;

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
      await widget.onSubmit(password);
      if (mounted) widget.onSaved();
    } on SessionEnded {
      return;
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
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FormLabel(AuthStrings.newPassword),
            AuthTextField(
              key: const ValueKey('password-new'),
              controller: _password,
              hint: AuthStrings.newPassword,
              icon: Icons.lock_outline_rounded,
              validator: _validatePassword,
              isPassword: true,
              autofillHints: const [AutofillHints.newPassword],
            ),
            const FormLabel(AuthStrings.newPasswordRepeat),
            AuthTextField(
              key: const ValueKey('password-repeat'),
              controller: _repeat,
              hint: AuthStrings.newPasswordRepeat,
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
              label: widget.action,
              showArrow: false,
              isLoading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
