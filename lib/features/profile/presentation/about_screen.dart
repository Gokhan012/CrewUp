import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/core_strings.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/text_sheet.dart';
import '../../auth/presentation/auth_strings.dart';
import '../../auth/presentation/legal_texts.dart';
import 'profile_strings.dart';
import 'widgets/profile_tiles.dart';

/// "Hakkında": the app, its version, the legal texts and the licenses.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    ProfileTile legal(IconData icon, String title, String body) => ProfileTile(
      icon: icon,
      label: title,
      onTap: () => showTextSheet(context, title: title, body: body),
    );
    return Scaffold(
      appBar: AppBar(title: const Text(ProfileStrings.about)),
      body: SingleChildScrollView(
        padding: AppSpacing.screenPadding.copyWith(
          bottom: AppSpacing.scrollBottom(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppLogo(size: 56, singleLine: true),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    ProfileStrings.version(CoreStrings.appVersion),
                    style: AppTextStyles.bodySecondary,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const Text(
                    ProfileStrings.aboutBody,
                    style: AppTextStyles.body,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            ProfileTileGroup(
              tiles: [
                legal(
                  Icons.description_outlined,
                  AuthStrings.termsOfUse,
                  LegalTexts.termsOfUse,
                ),
                legal(
                  Icons.privacy_tip_outlined,
                  AuthStrings.privacyPolicy,
                  LegalTexts.privacyPolicy,
                ),
                ProfileTile(
                  key: const ValueKey('about-licenses'),
                  icon: Icons.article_outlined,
                  label: ProfileStrings.licenses,
                  onTap: () => context.push(AppRoutes.licenses),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
