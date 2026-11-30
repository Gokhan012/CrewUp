import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/app_config.dart';
import '../../../core/capabilities.dart';
import '../../../core/clock.dart';
import '../../../core/core_strings.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/text_sheet.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event_member.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/events_strings.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../../friends/presentation/friend_code.dart';
import 'profile_strings.dart';
import 'widgets/debug_user_switcher.dart';
import 'widgets/profile_hero.dart';
import 'widgets/profile_stats_row.dart';
import 'widgets/profile_tiles.dart';

/// The signed-in user's own profile, opened from the header avatar.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _signingOut = false;

  Future<void> _signOut() async {
    if (_signingOut) return;
    final ok = await showConfirmDialog(
      context,
      title: ProfileStrings.signOutTitle,
      body: ProfileStrings.signOutBody,
      action: ProfileStrings.signOut,
      cancel: ProfileStrings.cancel,
    );
    if (!ok || !mounted) return;
    setState(() => _signingOut = true);
    // The router then replaces everything with the login screen.
    await ref.read(currentUserProvider.notifier).signOut();
    if (mounted) setState(() => _signingOut = false);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    // Signed out: the router is leaving this page.
    if (user == null) return const Scaffold();
    final can = ref.watch(capabilitiesProvider);
    final fake = !ref.watch(appConfigProvider).isSupabase;

    return Scaffold(
      appBar: AppBar(
        title: const Text(ProfileStrings.title),
        titleTextStyle: AppTextStyles.title.copyWith(color: Colors.white),
        foregroundColor: Colors.white,
        backgroundColor: AppColors.primaryBlue,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(gradient: AppGradients.primaryStrong),
          child: SizedBox.expand(),
        ),
      ),
      // Not a ListView, so every section is built (also in tests).
      body: SingleChildScrollView(
        key: const ValueKey('profile-scroll'),
        padding: EdgeInsets.only(bottom: AppSpacing.scrollBottom(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ProfileHero(user: user),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.xl,
                AppSpacing.screen,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ProfileStatsRow(),
                  const SizedBox(height: AppSpacing.xxl),
                  const _MyEvents(),
                  const SizedBox(height: AppSpacing.xxl),
                  ProfileTileGroup(
                    title: ProfileStrings.account,
                    tiles: [
                      ProfileTile(
                        key: const ValueKey('profile-tile-edit'),
                        icon: Icons.person_outline_rounded,
                        label: ProfileStrings.edit,
                        onTap: () => context.push(AppRoutes.editProfile),
                      ),
                      ProfileTile(
                        key: const ValueKey('profile-tile-password'),
                        icon: Icons.lock_outline_rounded,
                        label: ProfileStrings.changePassword,
                        onTap: () => context.push(AppRoutes.changePassword),
                      ),
                      if (can.friends) ...[
                        ProfileTile(
                          key: const ValueKey('profile-tile-blocked'),
                          icon: Icons.block_rounded,
                          label: ProfileStrings.blocked,
                          onTap: () => context.push(AppRoutes.profileBlocked),
                        ),
                        ProfileTile(
                          key: const ValueKey('profile-tile-code'),
                          icon: Icons.qr_code_2_rounded,
                          label: ProfileStrings.friendCode,
                          onTap: () => showMyFriendCodeSheet(context),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  ProfileTileGroup(
                    title: ProfileStrings.app,
                    tiles: [
                      ProfileTile(
                        key: const ValueKey('profile-tile-about'),
                        icon: Icons.info_outline_rounded,
                        label: ProfileStrings.about,
                        onTap: () => context.push(AppRoutes.about),
                      ),
                      ProfileTile(
                        key: const ValueKey('profile-tile-animations'),
                        icon: Icons.animation_rounded,
                        label: ProfileStrings.animations,
                        onTap: () => showTextSheet(
                          context,
                          title: ProfileStrings.animations,
                          body: ProfileStrings.animationsBody,
                        ),
                      ),
                    ],
                  ),
                  if (kDebugMode) ...[
                    const SizedBox(height: AppSpacing.xxl),
                    ProfileTileGroup(
                      title: ProfileStrings.developer,
                      tiles: [
                        ProfileTile(
                          key: const ValueKey('profile-tile-log'),
                          icon: Icons.bug_report_outlined,
                          label: CoreStrings.debugLogTitle,
                          onTap: () => context.push(AppRoutes.debugLog),
                        ),
                        if (fake)
                          ProfileTile(
                            key: const ValueKey('profile-tile-switch'),
                            icon: Icons.switch_account_outlined,
                            label: ProfileStrings.switchUser,
                            onTap: () => showDebugUserSwitcher(context, ref),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xxxl),
                  ProfileTileGroup(
                    tiles: [
                      ProfileTile(
                        key: const ValueKey('profile-sign-out'),
                        icon: Icons.logout_rounded,
                        label: ProfileStrings.signOut,
                        destructive: true,
                        busy: _signingOut,
                        onTap: _signOut,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// My next events, sideways.
class _MyEvents extends ConsumerWidget {
  const _MyEvents();

  static const _max = 5;
  static const _cardWidth = 264.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: ProfileStrings.myEvents,
          action: ProfileStrings.seeAll,
          onAction: () => context.go(AppRoutes.events),
        ),
        AsyncValueView(
          value: ref.watch(myEventsProvider),
          errorMessage: EventsStrings.loadError,
          errorPadding: EdgeInsets.zero,
          onRetry: () => ref.invalidate(myEventsProvider),
          loading: const SkeletonList(
            count: 1,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
          ),
          data: (all) {
            final events = upcomingEvents(all, now).take(_max).toList();
            if (events.isEmpty) {
              return EmptyState(
                icon: Icons.event_available_outlined,
                message: ProfileStrings.noEvents,
                actions: [
                  GradientButton(
                    key: const ValueKey('profile-plan-event'),
                    label: ProfileStrings.planEvent,
                    showArrow: false,
                    onPressed: () => context.push(AppRoutes.createEvent),
                  ),
                ],
              );
            }
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, MyEvent(:event)) in events.indexed) ...[
                      if (i > 0) const SizedBox(width: AppSpacing.md),
                      SizedBox(
                        width: _cardWidth,
                        child: EventCard(
                          key: ValueKey('profile-event-${event.id}'),
                          event: event,
                          heroTag: eventHeroTag('profile', event.id),
                          onTap: () => context.push(
                            AppRoutes.event(event.id),
                            extra: eventHeroTag('profile', event.id),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
