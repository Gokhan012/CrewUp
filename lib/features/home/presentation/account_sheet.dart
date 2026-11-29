import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_sheet.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/app_config.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/data/fake_auth_seed.dart';
import '../../auth/presentation/auth_providers.dart';
import 'home_strings.dart';

/// Opened from the avatar on the home screen: the signed-in user, "Çıkış Yap"
/// and, in debug builds only, a one-tap switch to any seeded fake user.
void showAccountSheet(BuildContext context) {
  showAppSheet<void>(context: context, builder: (_) => const _AccountSheet());
}

class _AccountSheet extends ConsumerWidget {
  const _AccountSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (user != null)
              ListTile(
                leading: UserAvatar(userId: user.id, name: user.fullName),
                title: Text(user.fullName, style: AppTextStyles.title),
                subtitle: Text(user.email),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: OutlinedButton.icon(
                onPressed: () async {
                  // Read before the sheet (and its ref) goes away.
                  final auth = ref.read(currentUserProvider.notifier);
                  Navigator.pop(context);
                  await auth.signOut();
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text(HomeStrings.signOut),
              ),
            ),
            // Debug only, and only with the fake backend.
            if (kDebugMode && !ref.watch(appConfigProvider).isSupabase) ...[
              const Divider(height: 24),
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 4),
                child: Text(
                  HomeStrings.debugSwitchUser,
                  style: AppTextStyles.label,
                ),
              ),
              for (final account in fakeSeedAccounts)
                ListTile(
                  leading: UserAvatar(
                    userId: account.user.id,
                    name: account.user.fullName,
                    size: 36,
                  ),
                  title: Text(account.user.fullName),
                  subtitle: Text(account.user.email),
                  trailing: account.user.id == user?.id
                      ? const Icon(Icons.check_rounded, color: AppColors.accent)
                      : null,
                  onTap: () {
                    Navigator.pop(context);
                    ref
                        .read(authRepositoryProvider)
                        .signIn(
                          email: account.user.email,
                          password: account.password,
                        );
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }
}
