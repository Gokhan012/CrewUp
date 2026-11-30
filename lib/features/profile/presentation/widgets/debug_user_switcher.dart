import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../app/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/data/fake_auth_seed.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../../auth/presentation/widgets/auth_layout.dart';
import '../profile_strings.dart';

/// Debug builds with the fake backend only: a one-tap switch to any
/// seeded user, ending on the home screen.
Future<void> showDebugUserSwitcher(BuildContext context, WidgetRef ref) async {
  final email = await showAppSheet<String>(
    context: context,
    builder: (_) => const _UserSwitcher(),
  );
  if (email == null || !context.mounted) return;
  // The account as stored: its password may have been changed.
  final account = ref.read(fakeUserStoreProvider).byEmail(email);
  if (account == null) return;
  final router = ref.read(routerProvider);
  try {
    await ref
        .read(authRepositoryProvider)
        .signIn(email: email, password: account.password);
    router.go(AppRoutes.home);
  } catch (error) {
    if (context.mounted) showAuthError(context, error);
  }
}

class _UserSwitcher extends ConsumerWidget {
  const _UserSwitcher();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider.select((u) => u?.id));
    final store = ref.watch(fakeUserStoreProvider);
    final users = [
      for (final seed in fakeSeedAccounts)
        store.byId(seed.user.id) ?? seed.user,
    ];
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.screen),
              child: SheetTitle(ProfileStrings.switchUser),
            ),
            for (final user in users)
              ListTile(
                key: ValueKey('switch-${user.id}'),
                leading: UserAvatar(
                  userId: user.id,
                  name: user.fullName,
                  avatarUrl: user.avatarUrl,
                  size: 36,
                ),
                title: Text(user.fullName),
                subtitle: Text(user.email),
                trailing: user.id == me
                    ? const Icon(Icons.check_rounded, color: AppColors.accent)
                    : null,
                onTap: () => Navigator.pop(context, user.email),
              ),
          ],
        ),
      ),
    );
  }
}
