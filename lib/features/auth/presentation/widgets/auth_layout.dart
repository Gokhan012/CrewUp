import '../../../../core/widgets/snack.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/forest_illustration.dart';
import '../../domain/auth_failure.dart';
import '../auth_strings.dart';

/// Scrollable auth page with the forest illustration pinned to the bottom of
/// the content (it moves up only when the content is taller than the screen).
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

/// "Hesabın yok mu? Kayıt Ol" style line with thin rules on both sides.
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

/// A link in the auth screens' running text: looks like [AppTextStyles.link]
/// but is a real button (screen readers say so) with a 48 dp tap target.
class AuthLinkButton extends StatelessWidget {
  const AuthLinkButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.underline = false,
  });

  /// Minimum tap target, also when the text is short or small.
  static const target = 48.0;

  final String label;
  final VoidCallback onPressed;
  final bool underline;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      minimumSize: const Size(target, target),
      // No side padding: the suffix ("'nı ve") follows the link directly.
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

/// Shows an auth error as a snack bar. Never shows raw exception text.
void showAuthError(BuildContext context, Object error) {
  final failure = error is AuthFailure ? error : UnknownAuthFailure(error);
  showFailureMessage(
    context,
    AuthStrings.failure(failure),
    unknown: failure is UnknownAuthFailure,
  );
}
