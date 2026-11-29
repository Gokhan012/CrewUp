import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_card.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/capabilities.dart';
import '../../../core/clock.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../album/presentation/album_strings.dart';
import '../../album/presentation/memories.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event_member.dart';
import '../../events/presentation/events_providers.dart';
import '../../notifications/presentation/notifications_providers.dart';
import '../../events/presentation/events_strings.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../../memory_stories/presentation/memory_stories_ready_card.dart';
import '../domain/day_part.dart';
import '../../highlights/presentation/highlights_strings.dart';
import 'account_sheet.dart';
import 'home_strings.dart';

/// "Ana Sayfa" as in 03-ana-sayfa.png (without "Anılar" until the album).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const invitesKey = Key('home-invites');
  static const headerKey = Key('home-header');
  static const logoKey = Key('home-logo');
  static const avatarKey = Key('home-avatar');
  static const upcomingKey = Key('home-upcoming');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final can = ref.watch(capabilitiesProvider);
    final user = ref.watch(currentUserProvider);
    final events = ref.watch(myEventsProvider);
    final now = ref.watch(clockProvider)();
    final greeting = HomeStrings.greeting(dayPartOf(now));

    // The content scrolls behind the floating bottom navigation and ends
    // above it.
    return SafeArea(
      bottom: false,
      // Not a ListView, so every section is built (also in tests).
      child: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: AppSpacing.scrollBottom(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Full width: the header applies the screen padding itself
            // (the same on both sides).
            AppHeader(
              key: HomeScreen.headerKey,
              leading: const AppLogo(
                key: HomeScreen.logoKey,
                size: 40,
                singleLine: true,
              ),
              actions: [
                HeaderAction(
                  key: const ValueKey('header-search'),
                  icon: Icons.search_rounded,
                  tooltip: HomeStrings.search,
                  onTap: () => context.push(AppRoutes.search),
                ),
                if (can.notifications)
                  HeaderAction(
                    key: const ValueKey('header-notifications'),
                    icon: Icons.notifications_none_rounded,
                    tooltip: HomeStrings.notifications,
                    onTap: () => context.push(AppRoutes.notifications),
                    badge:
                        ref.watch(unreadNotificationCountProvider).value ?? 0,
                  ),
                if (user != null)
                  HeaderAction(
                    key: const ValueKey('header-account'),
                    tooltip: HomeStrings.account,
                    onTap: () => showAccountSheet(context),
                    child: UserAvatar(
                      key: HomeScreen.avatarKey,
                      userId: user.id,
                      name: user.fullName,
                      size: HeaderAction.visual,
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 20),
                  Text.rich(
                    TextSpan(
                      style: AppTextStyles.headline.copyWith(
                        fontStyle: FontStyle.italic,
                      ),
                      children: [
                        TextSpan(text: '$greeting, '),
                        TextSpan(
                          text: '${user?.firstName ?? ''}!',
                          style: const TextStyle(color: AppColors.tileBlue),
                        ),
                        const TextSpan(text: ' 👋'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    HomeStrings.tagline,
                    style: AppTextStyles.bodySecondary,
                  ),
                  const SizedBox(height: 24),
                  if (can.memoryStories) const MemoryStoriesReadyCards(),
                  if (can.album)
                    MemoriesRow(
                      header: SectionHeader(
                        large: true,
                        icon: Icons.photo_outlined,
                        title: AlbumStrings.memories,
                        action: AlbumStrings.allMemories,
                        onAction: () => context.push(AppRoutes.memories),
                      ),
                    ),
                  AsyncValueView(
                    value: events,
                    errorMessage: EventsStrings.loadError,
                    onRetry: () => ref.invalidate(myEventsProvider),
                    errorPadding: EdgeInsets.zero,
                    loading: const SkeletonList(
                      count: 2,
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                    ),
                    data: (all) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _InvitesSection(invites: pendingInvites(all)),
                        const SizedBox(height: AppSpacing.xxl),
                        _UpcomingSection(upcoming: upcomingEvents(all, now)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const _HighlightsSection(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InvitesSection extends StatelessWidget {
  const _InvitesSection({required this.invites});

  final List<MyEvent> invites;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: HomeScreen.invitesKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          large: true,
          icon: Icons.mail_outline_rounded,
          title: HomeStrings.invites,
          badge: invites.length,
        ),
        if (invites.isEmpty)
          const EmptyState(
            icon: Icons.mark_email_read_outlined,
            message: HomeStrings.noInvites,
          )
        else
          LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, invite) in invites.indexed) ...[
                      if (i > 0) const SizedBox(width: 12),
                      SizedBox(
                        width: invites.length == 1
                            ? constraints.maxWidth
                            : constraints.maxWidth * 0.88,
                        child: _InviteCard(
                          key: ValueKey(invite.event.id),
                          invite: invite,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _InviteCard extends ConsumerStatefulWidget {
  const _InviteCard({super.key, required this.invite});

  final MyEvent invite;

  @override
  ConsumerState<_InviteCard> createState() => _InviteCardState();
}

class _InviteCardState extends ConsumerState<_InviteCard> {
  bool _busy = false;

  Future<void> _answer(Rsvp rsvp) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // On success the stream drops this invite and the card disappears.
      await ref
          .read(eventRepositoryProvider)
          .setRsvp(
            widget.invite.event.id,
            rsvp,
            userId: widget.invite.membership.userId,
          );
    } catch (error) {
      if (mounted) showEventError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.invite.event;
    final ownerName =
        ref.watch(profileProvider(event.ownerId)).value?.firstName ?? '';
    return AppCard(
      onTap: () => context.push(AppRoutes.event(event.id)),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CategoryBadge(category: event.category, size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title.copyWith(fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    IconLine(
                      icon: Icons.person_outline_rounded,
                      text: HomeStrings.invitedBy(ownerName),
                    ),
                    const SizedBox(height: 2),
                    IconLine(
                      icon: Icons.calendar_today_outlined,
                      text: eventTimeLabel(event),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Spacer(),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              // Each button takes at most half the row when space is
              // short; otherwise its natural size.
              Flexible(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _answer(Rsvp.no),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text(
                    HomeStrings.decline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: _GradientPill(
                  icon: Icons.check_rounded,
                  label: HomeStrings.accept,
                  onTap: _busy ? null : () => _answer(Rsvp.yes),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Small gradient pill button ("Katıl").
class _GradientPill extends StatelessWidget {
  const _GradientPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.6 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppGradients.primary,
          borderRadius: AppRadii.pillRadius,
          boxShadow: AppShadows.small,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: AppRadii.pillRadius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: Colors.white, size: 18),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.button.copyWith(fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UpcomingSection extends StatelessWidget {
  const _UpcomingSection({required this.upcoming});

  final List<MyEvent> upcoming;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: HomeScreen.upcomingKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          large: true,
          icon: Icons.calendar_month_outlined,
          title: HomeStrings.upcoming,
          action: HomeStrings.allEvents,
          onAction: () => context.go(AppRoutes.events),
        ),
        if (upcoming.isEmpty)
          const EmptyState(
            icon: Icons.event_available_outlined,
            message: HomeStrings.noUpcoming,
          ),
        for (final item in upcoming) ...[
          EventCard(
            event: item.event,
            heroTag: eventHeroTag('home', item.event.id),
            onTap: () => context.push(
              AppRoutes.event(item.event.id),
              extra: eventHeroTag('home', item.event.id),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AttendeeAvatars(eventId: item.event.id),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.accent,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

/// "Öne Çıkanlar": shortcuts to cross-event views. A tile whose feature is
/// off (Supabase mode, see [Capabilities]) is left out.
class _HighlightsSection extends ConsumerWidget {
  const _HighlightsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final can = ref.watch(capabilitiesProvider);
    final tiles = [
      (
        'calendar',
        Icons.calendar_month_outlined,
        HighlightsStrings.calendarTitle,
        HighlightsStrings.calendarBody,
        AppColors.tileBlueStrong,
        AppRoutes.calendar,
      ),
      if (can.tasks)
        (
          'tasks',
          Icons.checklist_rounded,
          HighlightsStrings.tasksTitle,
          HighlightsStrings.tasksBody,
          AppColors.tilePurple,
          AppRoutes.myTasks,
        ),
      if (can.expenses)
        (
          'balances',
          Icons.account_balance_wallet_outlined,
          HighlightsStrings.balancesTitle,
          HighlightsStrings.balancesBody,
          AppColors.tileGreenStrong,
          AppRoutes.myBalances,
        ),
      if (can.poll)
        (
          'polls',
          Icons.how_to_vote_outlined,
          HighlightsStrings.pollsTitle,
          HighlightsStrings.pollsBody,
          AppColors.tileOrangeStrong,
          AppRoutes.pendingPolls,
        ),
      if (can.album || can.memoryStories)
        (
          'memories',
          Icons.auto_awesome_outlined,
          HighlightsStrings.memoriesTitle,
          HighlightsStrings.memoriesBody,
          AppColors.primaryBlue,
          AppRoutes.myMemories,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          large: true,
          icon: Icons.star_border_rounded,
          title: HomeStrings.highlights,
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, (id, icon, title, body, color, route))
                    in tiles.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  SizedBox(
                    key: ValueKey('highlight-$id'),
                    width: 150,
                    child: PressScale(
                      child: Material(
                        color: color,
                        borderRadius: AppRadii.cardRadius,
                        child: InkWell(
                          borderRadius: AppRadii.cardRadius,
                          onTap: () => context.push(route),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(icon, color: Colors.white, size: 30),
                                const SizedBox(height: 12),
                                Text(
                                  title,
                                  style: AppTextStyles.title.copyWith(
                                    color: Colors.white,
                                    fontSize: 16,
                                  ),
                                ),
                                const Spacer(),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        body,
                                        style: AppTextStyles.label.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: Colors.white,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
