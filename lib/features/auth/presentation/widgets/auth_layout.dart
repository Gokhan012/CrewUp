import '../../../../core/widgets/snack.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radii.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/forest_illustration.dart';
import '../../domain/auth_failure.dart';
import '../auth_strings.dart';

class AuthLayout extends StatelessWidget {
  const AuthLayout({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
                  ),
                ),
                const Spacer(),
                const ForestIllustration(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AuthNotice extends StatelessWidget {
  const AuthNotice(this.text, {super.key, required this.icon});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: AppRadii.tileRadius,
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.body.copyWith(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }
}

class AuthSwitchLink extends StatelessWidget {
  const AuthSwitchLink({
    super.key,
    required this.question,
    required this.action,
    required this.onTap,
  });

  final String question;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const rule = Expanded(child: Divider(color: AppColors.border));
    return Row(
      children: [
        rule,
        Flexible(
          flex: 4,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(question, style: AppTextStyles.body),
                AuthLinkButton(label: action, onPressed: onTap),
              ],
            ),
          ),
        ),
        rule,
      ],
    );
  }
}

class AuthLinkButton extends StatelessWidget {
  const AuthLinkButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.underline = false,
  });

  static const target = 48.0;

  final String label;
  final VoidCallback onPressed;
  final bool underline;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      minimumSize: const Size(target, target),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.padded,
    ),
    child: Text(
      label,
      style: underline
          ? AppTextStyles.link.copyWith(
              decoration: TextDecoration.underline,
              decorationColor: AppTextStyles.link.color,
            )
          : AppTextStyles.link,
    ),
  );
}

void showAuthError(BuildContext context, Object error) {
  final failure = error is AuthFailure ? error : UnknownAuthFailure(error);
  showFailureMessage(
    context,
    AuthStrings.failure(failure),
    unknown: failure is UnknownAuthFailure,
  );
}
