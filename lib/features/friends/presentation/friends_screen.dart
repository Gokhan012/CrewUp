import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/motion.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/count_badge.dart';
import '../../../core/widgets/fade_through_branches.dart';
import 'friend_sheets.dart';
import '../../profile/presentation/widgets/profile_action.dart';
import 'friends_providers.dart';
import 'friends_sections.dart';
import 'friends_strings.dart';

/// The "Arkadaşlar" tab (fake mode only until step 7e): a header with
/// "Arkadaş ekle" and a menu ("Engellenenler"), and three sections, each
/// keeping its own scroll position: Arkadaşlarım, İstekler, Keşfet.
class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  int _section = 0;

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(friendsOverviewProvider);
    return Scaffold(
      appBar: AppHeader.title(
        FriendsStrings.title,
        actions: [
          HeaderAction(
            key: const ValueKey('friends-add'),
            icon: Icons.person_add_alt_1_rounded,
            tooltip: FriendsStrings.addFriend,
            onTap: () => showAddFriendSheet(context),
          ),
          const _MenuAction(),
          const ProfileAction(),
        ],
      ).asAppBar(),
      body: AsyncValueView(
        value: overview,
        errorMessage: FriendsStrings.loadError,
        onRetry: () => ref.invalidate(friendsOverviewProvider),
        data: (o) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                0,
                AppSpacing.screen,
                AppSpacing.sm,
              ),
              child: _SectionTabs(
                selected: _section,
                friendCount: o.friends.length,
                incoming: o.incoming.length,
                onSelect: (i) => setState(() => _section = i),
              ),
            ),
            Expanded(
              child: FadeThroughBranches(
                index: _section,
                children: [
                  MyFriendsSection(overview: o),
                  RequestsSection(overview: o),
                  DiscoverSection(overview: o),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The header's overflow menu: "Engellenenler".
class _MenuAction extends StatelessWidget {
  const _MenuAction();

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (buttonContext) => HeaderAction(
        key: const ValueKey('friends-menu'),
        icon: Icons.more_vert_rounded,
        tooltip: FriendsStrings.moreActions,
        onTap: () async {
          final box = buttonContext.findRenderObject()! as RenderBox;
          final overlay =
              Overlay.of(buttonContext).context.findRenderObject()!
                  as RenderBox;
          final choice = await showMenu<String>(
            context: buttonContext,
            position: RelativeRect.fromRect(
              box.localToGlobal(Offset.zero, ancestor: overlay) & box.size,
              Offset.zero & overlay.size,
            ),
            items: const [
              PopupMenuItem(
                value: 'blocked',
                child: Text(FriendsStrings.blockedList),
              ),
            ],
          );
          if (choice == 'blocked' && buttonContext.mounted) {
            buttonContext.push(AppRoutes.blockedUsers);
          }
        },
      ),
    );
  }
}

/// Three equal segments with an animated selection; the "İstekler" one
/// carries the incoming count.
class _SectionTabs extends StatelessWidget {
  const _SectionTabs({
    required this.selected,
    required this.friendCount,
    required this.incoming,
    required this.onSelect,
  });

  final int selected;
  final int friendCount;
  final int incoming;
  final void Function(int index) onSelect;

  @override
  Widget build(BuildContext context) {
    final labels = [
      FriendsStrings.myFriendsCount(friendCount),
      FriendsStrings.requests,
      FriendsStrings.discover,
    ];
    // A fixed small text scale keeps the three labels the same size
    // (they shrink together instead of one by one).
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.1,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: AppRadii.pillRadius,
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            for (final (i, label) in labels.indexed)
              Expanded(
                child: Semantics(
                  selected: selected == i,
                  button: true,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      key: ValueKey('friends-section-$i'),
                      borderRadius: AppRadii.pillRadius,
                      onTap: () => onSelect(i),
                      child: AnimatedContainer(
                        duration: Motion.duration(context, Motion.short),
                        curve: Motion.enter,
                        constraints: const BoxConstraints(minHeight: 44),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: selected == i
                              ? AppColors.accentSoft
                              : AppColors.accentSoft.withValues(alpha: 0),
                          borderRadius: AppRadii.pillRadius,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                label,
                                maxLines: 1,
                                style: AppTextStyles.label.copyWith(
                                  fontSize: 12.5,
                                  color: selected == i
                                      ? AppColors.primaryBlue
                                      : AppColors.textSecondary,
                                  fontWeight: selected == i
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                              ),
                              if (i == 1 && incoming > 0) ...[
                                const SizedBox(width: AppSpacing.xs),
                                CountBadge(
                                  incoming,
                                  key: const ValueKey('requests-badge'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
