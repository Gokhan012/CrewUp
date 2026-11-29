import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/gradient_button.dart';
import 'auth_providers.dart';
import 'auth_strings.dart';
import 'auth_validators.dart';
import 'widgets/auth_layout.dart';
import 'widgets/auth_text_field.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      // On success the router redirects to the home screen.
      await ref
          .read(authRepositoryProvider)
          .signIn(email: _email.text.trim(), password: _password.text);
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
        Align(
          alignment: Alignment.centerLeft,
          // Hidden debug log (debug builds only).
          child: GestureDetector(
            onLongPress: kDebugMode
                ? () => context.push(AppRoutes.debugLog)
                : null,
            child: const AppLogo(),
          ),
        ),
        const SizedBox(height: 28),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Expanded(child: _Headline()),
            // On narrow phones the headline needs the whole width, or
            // "Organize" would break in the middle of the word.
            if (MediaQuery.sizeOf(context).width >= 360) ...const [
              SizedBox(width: 8),
              _HeroCollage(),
            ],
          ],
        ),
        const SizedBox(height: 28),
        if (ref.watch(sessionExpiredProvider)) ...[
          const _SessionExpiredNotice(),
          const SizedBox(height: 14),
        ],
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              children: [
                AuthTextField(
                  controller: _email,
                  hint: AuthStrings.email,
                  icon: Icons.mail_outline_rounded,
                  validator: AuthValidators.email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                ),
                const SizedBox(height: 14),
                AuthTextField(
                  controller: _password,
                  hint: AuthStrings.password,
                  icon: Icons.lock_outline_rounded,
                  validator: AuthValidators.loginPassword,
                  isPassword: true,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _submit(),
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => context.push(AppRoutes.forgotPassword),
            child: const Text(AuthStrings.forgotPasswordLink),
          ),
        ),
        const SizedBox(height: 8),
        GradientButton(
          label: AuthStrings.signInButton,
          isLoading: _submitting,
          onPressed: _submit,
        ),
        const SizedBox(height: 24),
        AuthSwitchLink(
          question: AuthStrings.noAccount,
          action: AuthStrings.signUpLink,
          onTap: () => context.push(AppRoutes.signUp),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// "Oturumun sona erdi": the session ended on its own (expired, user
/// deleted). Gone after the next sign-in.
class _SessionExpiredNotice extends StatelessWidget {
  const _SessionExpiredNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('session-expired'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: AppRadii.tileRadius,
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_clock_outlined, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              AuthStrings.sessionExpired,
              style: AppTextStyles.body.copyWith(color: AppColors.error),
            ),
          ),
        ],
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
        const Text(AuthStrings.loginHeadline1, style: AppTextStyles.display),
        Text(
          AuthStrings.loginHeadline2,
          style: AppTextStyles.display.copyWith(color: AppColors.tileBlue),
        ),
        const SizedBox(height: 14),
        const Text(AuthStrings.loginSubtitle, style: AppTextStyles.body),
      ],
    );
  }
}

/// Three tilted cards with event icons (picnic, concert, hiking) inside a
/// soft circle. An original stand-in for the photos of the mockup.
class _HeroCollage extends StatelessWidget {
  const _HeroCollage();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 130,
        height: 160,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.accentSoft, width: 6),
                ),
              ),
            ),
            const Positioned(
              right: 0,
              top: 4,
              child: _CollageCard(
                angle: 0.18,
                color: AppColors.tileGreen,
                icon: Icons.park_rounded,
              ),
            ),
            const Positioned(
              left: 0,
              top: 50,
              child: _CollageCard(
                angle: -0.2,
                color: AppColors.tilePurple,
                icon: Icons.music_note_rounded,
              ),
            ),
            const Positioned(
              right: 4,
              bottom: 0,
              child: _CollageCard(
                angle: 0.12,
                color: AppColors.tileBlue,
                icon: Icons.landscape_rounded,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CollageCard extends StatelessWidget {
  const _CollageCard({
    required this.angle,
    required this.color,
    required this.icon,
  });

  final double angle;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: 66,
        height: 66,
        decoration: BoxDecoration(
          color: color,
          borderRadius: AppRadii.tileRadius,
          border: Border.all(color: AppColors.card, width: 3),
          boxShadow: AppShadows.soft,
        ),
        child: Icon(icon, color: AppColors.card, size: 32),
      ),
    );
  }
}
