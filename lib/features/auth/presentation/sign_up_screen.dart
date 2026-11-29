import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_sheet.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/gradient_button.dart';
import 'auth_providers.dart';
import 'auth_strings.dart';
import 'auth_validators.dart';
import 'legal_texts.dart';
import 'widgets/auth_layout.dart';
import 'widgets/auth_text_field.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordRepeat = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _password.dispose();
    _passwordRepeat.dispose();
    super.dispose();
  }

  void _backToLogin() =>
      context.canPop() ? context.pop() : context.go(AppRoutes.login);

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      // On success the user is signed in and the router goes home.
      await ref
          .read(authRepositoryProvider)
          .signUp(
            fullName: _fullName.text.trim(),
            email: _email.text.trim(),
            password: _password.text,
          );
    } catch (error) {
      if (mounted) showAuthError(context, error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      children: [
        Row(
          children: [
            _BackButton(onPressed: _backToLogin),
            const SizedBox(width: 16),
            const Flexible(child: AppLogo(size: 48)),
          ],
        ),
        const SizedBox(height: 24),
        const Row(
          children: [
            Expanded(child: _Headline()),
            SizedBox(width: 8),
            _CalendarBadge(),
          ],
        ),
        const SizedBox(height: 20),
        const _FeatureTiles(),
        const SizedBox(height: 20),
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuthTextField(
                  controller: _fullName,
                  hint: AuthStrings.fullName,
                  icon: Icons.person_outline_rounded,
                  validator: AuthValidators.fullName,
                  keyboardType: TextInputType.name,
                  autofillHints: const [AutofillHints.name],
                ),
                const SizedBox(height: 12),
                AuthTextField(
                  controller: _email,
                  hint: AuthStrings.email,
                  icon: Icons.mail_outline_rounded,
                  validator: AuthValidators.email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                ),
                const SizedBox(height: 12),
                AuthTextField(
                  controller: _password,
                  hint: AuthStrings.password,
                  icon: Icons.lock_outline_rounded,
                  validator: AuthValidators.newPassword,
                  isPassword: true,
                  autofillHints: const [AutofillHints.newPassword],
                ),
                const SizedBox(height: 12),
                AuthTextField(
                  controller: _passwordRepeat,
                  hint: AuthStrings.passwordRepeat,
                  icon: Icons.lock_outline_rounded,
                  validator: (value) =>
                      AuthValidators.passwordRepeat(value, _password.text),
                  isPassword: true,
                  textInputAction: TextInputAction.done,
                ),
                const SizedBox(height: 8),
                const _TermsField(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        GradientButton(
          label: AuthStrings.signUpButton,
          isLoading: _submitting,
          onPressed: _submit,
        ),
        const SizedBox(height: 24),
        AuthSwitchLink(
          question: AuthStrings.haveAccount,
          action: AuthStrings.signInLink,
          onTap: _backToLogin,
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadii.tileRadius,
        boxShadow: AppShadows.soft,
      ),
      child: IconButton(
        tooltip: AuthStrings.back,
        icon: const Icon(Icons.arrow_back_rounded),
        color: AppColors.textPrimary,
        onPressed: onPressed,
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            style: AppTextStyles.display.copyWith(fontStyle: FontStyle.italic),
            children: const [
              TextSpan(text: AuthStrings.signUpTitle1),
              TextSpan(
                text: AuthStrings.signUpTitle2,
                style: TextStyle(color: AppColors.tileBlue),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text(AuthStrings.signUpSubtitle, style: AppTextStyles.body),
      ],
    );
  }
}

class _CalendarBadge extends StatelessWidget {
  const _CalendarBadge();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Transform.rotate(
        angle: 0.12,
        child: Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: AppRadii.cardRadius,
            boxShadow: AppShadows.soft,
          ),
          child: const Icon(
            Icons.event_available_rounded,
            size: 52,
            color: AppColors.accent,
          ),
        ),
      ),
    );
  }
}

class _FeatureTiles extends StatelessWidget {
  const _FeatureTiles();

  static const _features = [
    (Icons.calendar_month_outlined, AuthStrings.featurePlan),
    (Icons.groups_outlined, AuthStrings.featureInvite),
    (Icons.fact_check_outlined, AuthStrings.featureTasks),
    (Icons.savings_outlined, AuthStrings.featureExpenses),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, (icon, label)) in _features.indexed) ...[
          if (index > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: AppRadii.tileRadius,
                boxShadow: AppShadows.soft,
              ),
              child: Column(
                children: [
                  Icon(icon, color: AppColors.accent, size: 28),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.label,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Terms checkbox as a form field, so `validate()` reports it like the
/// text fields.
class _TermsField extends StatelessWidget {
  const _TermsField();

  void _showText(BuildContext context, String title, String body) {
    showAppSheet<void>(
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
  }

  @override
  Widget build(BuildContext context) {
    Widget link(String text, String body) => AuthLinkButton(
      label: text,
      underline: true,
      onPressed: () => _showText(context, text, body),
    );

    return FormField<bool>(
      initialValue: false,
      validator: AuthValidators.termsAccepted,
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Checkbox(
                value: field.value ?? false,
                onChanged: field.didChange,
                isError: field.hasError,
              ),
              // Links as 48 dp buttons; the words wrap between them.
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    link(AuthStrings.termsOfUse, LegalTexts.termsOfUse),
                    const Text(
                      AuthStrings.termsSuffix,
                      style: AppTextStyles.body,
                    ),
                    link(AuthStrings.privacyPolicy, LegalTexts.privacyPolicy),
                    const Text(
                      AuthStrings.privacySuffix,
                      style: AppTextStyles.body,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (field.hasError)
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Text(
                field.errorText!,
                style: const TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}
