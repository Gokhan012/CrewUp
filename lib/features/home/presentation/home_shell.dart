import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/capabilities.dart';
import '../../../core/motion.dart';
import '../../../core/widgets/count_badge.dart';
import '../../../core/widgets/press_scale.dart';
import '../../friends/presentation/friends_providers.dart';
import '../../messages/presentation/messages_providers.dart';
import 'home_strings.dart';

/// Signed-in shell: the tabs plus the floating bottom navigation.
/// "Oluştur" is the single way to start creating from the navigation.
///
/// Each tab is a branch of a stateful shell route: it keeps its own
/// navigator, state and scroll position while another tab is shown.
/// Search and notifications belong to the home tab, friend details to the
/// friends tab; messages have their own tab.
///
/// The body extends behind the bar ([Scaffold.extendBody]); the Scaffold
/// then reports the bar's height as the body's bottom padding, which
/// scrollables add through [AppSpacing.scrollBottom], so the last item is
/// never covered.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.shell});

  /// Branch order of the router (see router.dart).
  static const homeBranch = 0;
  static const eventsBranch = 1;
  static const createBranch = 2;
  static const messagesBranch = 3;
  static const friendsBranch = 4;

  final StatefulNavigationShell shell;

  /// Shows [branch]; tapping the tab that is already shown goes back to
  /// its first page.
  void _select(int branch) =>
      shell.goBranch(branch, initialLocation: branch == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    // While the keyboard is open the bar is hidden instead of riding on
    // top of it; the tab's own page handles the keyboard.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: keyboardOpen
          ? null
          : AppBottomNav(selected: shell.currentIndex, onSelect: _select),
    );
  }
}

/// The floating bottom navigation: a white pill-shaped bar (12 dp from the
/// sides, 12 dp above the system inset) with five equal slots. Ana Sayfa,
/// Etkinlikler, Mesajlar and Arkadaşlar have an icon and a one-line label,
/// the selected icon on a small light-blue pill that slides between slots;
/// "Oluştur" is a round gradient button inside the bar, its label in line
/// with the others. Shadows are painted outside any clip.
class AppBottomNav extends ConsumerWidget {
  const AppBottomNav({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  static const barHeight = 68.0;

  static const slotCount = 5;
  static const sideMargin = 12.0;
  static const bottomMargin = 12.0;
  static const radius = barHeight / 2;

  /// Keeps the end slots clear of the bar's round ends.
  static const innerPadding = 4.0;
  static const createSize = 38.0;
  static const createTop = 3.0;

  /// Icons start here in every slot, so the pill can sit behind them at any
  /// text scale; the labels follow below.
  static const iconTop = 11.0;
  static const iconHeight = 28.0;
  static const maxTextScale = 1.2;

  /// The bar's whole height above the system inset: what the body's
  /// bottom padding becomes on the tabs.
  static const extent = barHeight + bottomMargin;

  /// Selected icon/label: 6.9:1 on white (WCAG AA).
  static const selectedColor = AppColors.primaryBlue;

  /// Unselected icon/label: ~5.3:1 on white.
  static const unselectedColor = AppColors.textSecondary;

  /// The selection pill behind the icon only.
  static const pillWidth = 48.0;
  static const pillHeight = 30.0;

  final int selected;
  final void Function(int branch) onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final social = ref.watch(capabilitiesProvider).friends;
    final friendsBadge = social ? ref.watch(friendsBadgeProvider) : 0;
    final messagesBadge = social
        ? ref.watch(unreadMessagesProvider).value ?? 0
        : 0;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final duration = Motion.duration(context, Motion.medium);

    // Content scrolling behind the bar fades into the page color below
    // it, so nothing reads as touching the screen edge.
    return DecoratedBox(
      key: const ValueKey('bottom-nav'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.background.withValues(alpha: 0),
            AppColors.background,
          ],
          stops: const [0.25, 0.7],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          sideMargin,
          0,
          sideMargin,
          bottomMargin + bottom,
        ),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: maxTextScale,
          child: SizedBox(
            height: barHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final slot =
                    (constraints.maxWidth - 2 * innerPadding) / slotCount;
                final pill = pillWidth.clamp(0.0, slot).toDouble();
                // Narrow slots (small phones): a slightly smaller label.
                final labelSize = slot < 72 ? 10.5 : 11.5;
                Widget tab(
                  int branch,
                  IconData icon,
                  String label, {
                  int badge = 0,
                }) => _NavSlot(
                  key: ValueKey('nav-$branch'),
                  icon: icon,
                  label: label,
                  selected: selected == branch,
                  badge: badge,
                  labelSize: labelSize,
                  onTap: () => onSelect(branch),
                );

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // The bar: shadow and border outside any clip.
                    Positioned.fill(
                      child: DecoratedBox(
                        key: const ValueKey('bottom-nav-bar'),
                        decoration: BoxDecoration(
                          color: AppColors.card,
                          borderRadius: BorderRadius.circular(radius),
                          border: Border.all(color: AppColors.border),
                          boxShadow: AppShadows.floating,
                        ),
                      ),
                    ),
                    // The selection pill, sliding between the slots.
                    AnimatedPositioned(
                      key: const ValueKey('nav-indicator'),
                      duration: duration,
                      curve: Motion.enter,
                      left: innerPadding + slot * selected + (slot - pill) / 2,
                      top: iconTop + (iconHeight - pillHeight) / 2,
                      width: pill,
                      height: pillHeight,
                      child: AnimatedOpacity(
                        duration: duration,
                        opacity: selected == HomeShell.createBranch ? 0 : 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.accentSoft,
                            borderRadius: BorderRadius.circular(pillHeight / 2),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      left: innerPadding,
                      right: innerPadding,
                      child: Row(
                        children: [
                          Expanded(
                            child: tab(
                              HomeShell.homeBranch,
                              Icons.home_outlined,
                              HomeStrings.navHome,
                            ),
                          ),
                          Expanded(
                            child: tab(
                              HomeShell.eventsBranch,
                              Icons.calendar_today_outlined,
                              HomeStrings.navEvents,
                            ),
                          ),
                          Expanded(
                            child: _NavSlot(
                              key: const ValueKey(
                                'nav-${HomeShell.createBranch}',
                              ),
                              label: HomeStrings.navCreate,
                              selected: selected == HomeShell.createBranch,
                              labelSize: labelSize,
                              emphasized: true,
                              onTap: () => onSelect(HomeShell.createBranch),
                            ),
                          ),
                          Expanded(
                            child: tab(
                              HomeShell.messagesBranch,
                              Icons.chat_bubble_outline_rounded,
                              HomeStrings.navMessages,
                              badge: messagesBadge,
                            ),
                          ),
                          Expanded(
                            child: tab(
                              HomeShell.friendsBranch,
                              Icons.people_outline_rounded,
                              HomeStrings.navFriends,
                              badge: friendsBadge,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // The "Oluştur" button.
                    Positioned(
                      top: createTop,
                      left:
                          innerPadding +
                          slot * HomeShell.createBranch +
                          (slot - createSize) / 2,
                      child: _CreateButton(
                        selected: selected == HomeShell.createBranch,
                        onTap: () => onSelect(HomeShell.createBranch),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// One slot: icon (with an optional badge) above a one-line label, the
/// whole slot tappable. Without [icon] (the "Oluştur" slot) only the label
/// is drawn; the round button sits above it.
class _NavSlot extends StatelessWidget {
  const _NavSlot({
    super.key,
    this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge = 0,
    this.labelSize = 11.5,
    this.emphasized = false,
  });

  final IconData? icon;
  final double labelSize;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badge;

  /// Drawn in the selected color even when not selected ("Oluştur").
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final color = selected || emphasized
        ? AppBottomNav.selectedColor
        : AppBottomNav.unselectedColor;
    final icon = this.icon;
    return Semantics(
      selected: selected,
      button: true,
      label: badge > 0 ? HomeStrings.navWithBadge(label, badge) : label,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppBottomNav.radius),
          child: Padding(
            padding: const EdgeInsets.only(
              top: AppBottomNav.iconTop,
              bottom: AppSpacing.sm,
            ),
            child: Column(
              children: [
                // Empty in the "Oluştur" slot, to keep its label in line.
                SizedBox(
                  height: AppBottomNav.iconHeight,
                  child: icon == null
                      ? null
                      : Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            Icon(icon, size: 24, color: color),
                            if (badge > 0)
                              Positioned(
                                top: -4,
                                right: -14,
                                child: CountBadge(
                                  badge,
                                  key: ValueKey('tab-badge-$label'),
                                ),
                              ),
                          ],
                        ),
                ),
                // Bottom-aligned, so all labels share a line; shrinks a
                // little in narrow slots instead of being cut.
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: AppTextStyles.label.copyWith(
                          color: color,
                          fontSize: labelSize,
                          fontWeight: selected || emphasized
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The round gradient "+" inside the bar: a colored shadow outside
/// the clip, press-scale, and a ring when "Oluştur" is the shown tab.
class _CreateButton extends StatelessWidget {
  const _CreateButton({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const size = AppBottomNav.createSize;
    // Long press shows what it does; the slot below carries the label.
    return Tooltip(
      message: HomeStrings.createEvent,
      child: ExcludeSemantics(
        child: PressScale(
          child: AnimatedContainer(
            key: const ValueKey('nav-create-button'),
            duration: Motion.duration(context, Motion.short),
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppGradients.primary,
              boxShadow: AppShadows.button,
              border: selected
                  ? Border.all(color: AppColors.accentSoft, width: 3)
                  : null,
            ),
            child: Material(
              type: MaterialType.transparency,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: const Icon(
                  Icons.add_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
