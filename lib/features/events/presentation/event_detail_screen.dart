import '../../../core/widgets/snack.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/motion.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/capabilities.dart';
import '../../../core/clock.dart';
import '../../album/presentation/album_screen.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../expenses/presentation/expenses_summary_card.dart';
import '../../poll/presentation/poll_summary_card.dart';
import '../../tasks/presentation/tasks_summary_card.dart';
import '../../memory_stories/presentation/memory_stories_strings.dart';
import '../domain/event.dart';
import '../domain/event_member.dart';
import 'event_styles.dart';
import 'events_providers.dart';
import 'events_strings.dart';
import 'widgets/event_widgets.dart';

class EventDetailScreen extends ConsumerWidget {
  const EventDetailScreen({super.key, required this.eventId, this.heroTag});

  final String eventId;

  /// Tag of the list card's category badge this page was opened from
  /// ([eventHeroTag]); the header's badge flies from it.
  final String? heroTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    final event = ref.watch(eventProvider(eventId));
    final members = ref.watch(eventMembersProvider(eventId));

    if ((event.hasError && !event.hasValue) ||
        (members.hasError && !members.hasValue)) {
      return _Message(
        text: EventsStrings.loadError,
        error: true,
        onRetry: () {
          ref.invalidate(eventProvider(eventId));
          ref.invalidate(eventMembersProvider(eventId));
        },
      );
    }
    if (!event.hasValue || !members.hasValue) {
      // The list the page was opened from already has the event: its
      // header shows (and the badge can fly) while the rest loads.
      final cached = ref
          .watch(myEventsProvider)
          .value
          ?.where((e) => e.event.id == eventId)
          .firstOrNull
          ?.event;
      return _Loading(event: cached, heroTag: heroTag);
    }
    final me = members.requireValue
        .where((m) => m.userId == userId)
        .firstOrNull;
    // Like RLS: only members see the event.
    if (event.requireValue == null || me == null) {
      return const _Message(
        title: EventsStrings.notFound,
        text: EventsStrings.notFoundBody,
      );
    }
    return _EventDetail(
      event: event.requireValue!,
      members: members.requireValue,
      me: me,
      heroTag: heroTag,
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    this.title,
    required this.text,
    this.error = false,
    this.onRetry,
  });

  final String? title;
  final String text;
  final bool error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: error
            ? ErrorState(message: text, onRetry: onRetry)
            : EmptyState(
                icon: Icons.event_busy_outlined,
                title: title,
                message: text,
              ),
      ),
    );
  }
}

/// While the event loads: its header if the event is already known (from
/// the list), otherwise a placeholder, and skeleton rows below.
class _Loading extends StatelessWidget {
  const _Loading({required this.event, required this.heroTag});

  final Event? event;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final event = this.event;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          0,
          AppSpacing.screen,
          AppSpacing.xxxl,
        ),
        children: [
          if (event != null)
            _Header(
              event: event,
              attending: 0,
              finished: false,
              heroTag: heroTag,
              showBudget: false,
            )
          else
            SkeletonBox(height: 160, radius: AppRadii.cardRadius),
          const SizedBox(height: AppSpacing.lg),
          const SkeletonList(
            count: 3,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }
}

class _EventDetail extends ConsumerWidget {
  const _EventDetail({
    required this.event,
    required this.members,
    required this.me,
    required this.heroTag,
  });

  final Event event;
  final List<EventMember> members;
  final EventMember me;
  final String? heroTag;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: EventsStrings.deleteTitle,
      body: EventsStrings.deleteBody,
      action: EventsStrings.delete,
      cancel: EventsStrings.cancel,
    );
    if (!ok || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(eventRepositoryProvider)
          .deleteEvent(event.id, userId: me.userId);
      if (context.mounted) context.go(AppRoutes.events);
      messenger.showSnackBar(
        const SnackBar(content: Text(EventsStrings.deleted)),
      );
    } catch (error) {
      if (context.mounted) showEventError(context, error);
    }
  }

  Future<void> _leave(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: EventsStrings.leaveTitle,
      body: EventsStrings.leaveBody,
      action: EventsStrings.leave,
      cancel: EventsStrings.cancel,
    );
    if (!ok || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(eventRepositoryProvider)
          .leaveEvent(event.id, userId: me.userId);
      if (context.mounted) context.go(AppRoutes.events);
      messenger.showSnackBar(const SnackBar(content: Text(EventsStrings.left)));
    } catch (error) {
      if (context.mounted) showEventError(context, error);
    }
  }

  Future<void> _setFinished(
    BuildContext context,
    WidgetRef ref, {
    required bool finished,
  }) async {
    final ok = await showConfirmDialog(
      context,
      title: finished ? EventsStrings.completeTitle : EventsStrings.reopenTitle,
      body: finished ? EventsStrings.completeBody : EventsStrings.reopenBody,
      action: finished ? EventsStrings.complete : EventsStrings.reopen,
      cancel: EventsStrings.cancel,
      destructive: false,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref
          .read(eventRepositoryProvider)
          .setFinished(event.id, finished: finished, userId: me.userId);
    } catch (error) {
      if (context.mounted) showEventError(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwner = event.isOwnedBy(me.userId);
    final finished = event.isFinished(ref.watch(clockProvider)());
    final can = ref.watch(capabilitiesProvider);
    final markedFinished = event.status == EventStatus.finished;
    final sorted = [
      ...members.where((m) => m.isOwner),
      ...members.where((m) => !m.isOwner),
    ];

    return Scaffold(
      appBar: AppBar(
        actions: [
          PopupMenuButton<String>(
            tooltip: EventsStrings.menu,
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (value) => switch (value) {
              'edit' => context.push(AppRoutes.editEvent(event.id)),
              'complete' => _setFinished(context, ref, finished: true),
              'reopen' => _setFinished(context, ref, finished: false),
              'summary' => context.push(AppRoutes.eventSummary(event.id)),
              'delete' => _delete(context, ref),
              _ => _leave(context, ref),
            },
            itemBuilder: (_) => [
              if (isOwner) ...[
                const PopupMenuItem(
                  value: 'edit',
                  child: Text(EventsStrings.edit),
                ),
                if (!finished)
                  const PopupMenuItem(
                    value: 'complete',
                    child: Text(EventsStrings.complete),
                  ),
                if (markedFinished)
                  const PopupMenuItem(
                    value: 'reopen',
                    child: Text(EventsStrings.reopen),
                  ),
              ],
              if (can.summary)
                const PopupMenuItem(
                  value: 'summary',
                  child: Text(EventsStrings.summary),
                ),
              if (isOwner)
                const PopupMenuItem(
                  value: 'delete',
                  child: Text(EventsStrings.delete),
                )
              else
                const PopupMenuItem(
                  value: 'leave',
                  child: Text(EventsStrings.leave),
                ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        // Not a ListView: the page is short and every section stays built.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                event: event,
                attending: members.where((m) => m.rsvp == Rsvp.yes).length,
                finished: finished,
                heroTag: heroTag,
              ),
              if (finished && can.memoryStories) ...[
                const SizedBox(height: 16),
                GradientButton(
                  label: MemoryStoriesStrings.watch,
                  onPressed: () =>
                      context.push(AppRoutes.eventMemoryStories(event.id)),
                ),
              ],
              if (finished && can.summary) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () =>
                      context.push(AppRoutes.eventSummary(event.id)),
                  icon: const Icon(Icons.summarize_outlined),
                  label: const Text(EventsStrings.seeSummary),
                ),
              ],
              // Features without a Supabase backend yet are hidden (7b-7d).
              if (can.poll) ...[
                const SizedBox(height: 16),
                PollSummaryCard(event: event),
              ],
              if (can.tasks) ...[
                const SizedBox(height: 16),
                TasksSummaryCard(eventId: event.id),
              ],
              if (can.expenses) ...[
                const SizedBox(height: 16),
                ExpensesSummaryCard(eventId: event.id),
              ],
              if (can.album) ...[
                const SizedBox(height: 16),
                AlbumSummaryCard(eventId: event.id),
              ],
              if (event.description != null) ...[
                const SizedBox(height: 16),
                _Card(
                  child: Text(event.description!, style: AppTextStyles.body),
                ),
              ],
              const SizedBox(height: 16),
              _InviteCard(event: event),
              const SizedBox(height: 24),
              const SectionHeader(title: EventsStrings.myRsvp),
              _RsvpButtons(eventId: event.id, me: me),
              const SizedBox(height: 24),
              SectionHeader(
                title: '${EventsStrings.members} (${members.length})',
              ),
              _RsvpCounts(members: members),
              const SizedBox(height: 12),
              _Card(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [for (final m in sorted) _MemberTile(member: m)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadii.cardRadius,
        boxShadow: AppShadows.soft,
      ),
      child: child,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.event,
    required this.attending,
    required this.finished,
    required this.heroTag,
    this.showBudget = true,
  });

  final Event event;
  final bool finished;
  final String? heroTag;

  /// Off while loading: the total needs the member count.
  final bool showBudget;

  /// Members who said yes; the total budget uses at least 1.
  final int attending;

  @override
  Widget build(BuildContext context) {
    const onColor = Colors.white;
    final heroTag = this.heroTag;
    // A rounded square like the list card's badge, so the hero flight
    // between them is a plain cross-fade.
    final badge = Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: onColor.withValues(alpha: 0.22),
        borderRadius: AppRadii.tileRadius,
      ),
      child: Icon(event.category.icon, color: onColor, size: 26),
    );
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: event.category.color,
        borderRadius: AppRadii.cardRadius,
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              heroTag == null
                  ? badge
                  : CategoryHero(tag: heroTag, child: badge),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  EventsStrings.category(event.category),
                  style: AppTextStyles.label.copyWith(color: onColor),
                ),
              ),
              if (finished)
                Container(
                  key: const Key('event-finished'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: onColor.withValues(alpha: 0.22),
                    borderRadius: AppRadii.pillRadius,
                  ),
                  child: Text(
                    EventsStrings.finished,
                    style: AppTextStyles.label.copyWith(color: onColor),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            event.title,
            style: AppTextStyles.headline.copyWith(color: onColor),
          ),
          const SizedBox(height: 10),
          if (event.location != null) ...[
            IconLine(
              icon: Icons.place_outlined,
              text: event.location!,
              color: onColor,
              maxLines: 2,
            ),
            const SizedBox(height: 4),
          ],
          IconLine(
            icon: Icons.calendar_today_outlined,
            text: eventTimeLabel(event),
            color: onColor,
          ),
          if (event.budgetPerPerson case final budget? when showBudget) ...[
            const SizedBox(height: 4),
            IconLine(
              icon: Icons.account_balance_wallet_outlined,
              text: EventsStrings.budgetLine(
                budget,
                budget * (attending < 1 ? 1 : attending),
              ),
              color: onColor,
              maxLines: 2,
            ),
          ],
        ],
      ),
    );
  }
}

class _InviteCard extends ConsumerWidget {
  const _InviteCard({required this.event});

  final Event event;

  Future<void> _share(WidgetRef ref) async {
    final owner = await ref.read(profileProvider(event.ownerId).future);
    await SharePlus.instance.share(
      ShareParams(
        text: EventsStrings.inviteText(
          ownerFirstName: owner?.firstName ?? '',
          title: event.title,
          code: event.inviteCode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(EventsStrings.inviteCode, style: AppTextStyles.label),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  event.inviteCode,
                  style: AppTextStyles.display.copyWith(
                    letterSpacing: 6,
                    color: AppColors.accent,
                  ),
                ),
              ),
              IconButton(
                tooltip: EventsStrings.copyCode,
                icon: const Icon(Icons.copy_rounded),
                color: AppColors.accent,
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: event.inviteCode),
                  );
                  if (context.mounted) {
                    showMessage(context, EventsStrings.codeCopied);
                  }
                },
              ),
            ],
          ),
          const Text(
            EventsStrings.inviteCodeHint,
            style: AppTextStyles.bodySecondary,
          ),
          const SizedBox(height: 14),
          GradientButton(
            label: EventsStrings.invite,
            onPressed: () => _share(ref),
          ),
        ],
      ),
    );
  }
}

class _RsvpButtons extends ConsumerStatefulWidget {
  const _RsvpButtons({required this.eventId, required this.me});

  final String eventId;
  final EventMember me;

  @override
  ConsumerState<_RsvpButtons> createState() => _RsvpButtonsState();
}

class _RsvpButtonsState extends ConsumerState<_RsvpButtons> {
  bool _busy = false;

  Future<void> _set(Rsvp rsvp) async {
    if (_busy || rsvp == widget.me.rsvp) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(eventRepositoryProvider)
          .setRsvp(widget.eventId, rsvp, userId: widget.me.userId);
    } catch (error) {
      if (mounted) showEventError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (i, rsvp) in const [
          Rsvp.yes,
          Rsvp.maybe,
          Rsvp.no,
        ].indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _RsvpPill(
              rsvp: rsvp,
              selected: widget.me.rsvp == rsvp,
              onTap: _busy ? null : () => _set(rsvp),
            ),
          ),
        ],
      ],
    );
  }
}

class _RsvpPill extends StatelessWidget {
  const _RsvpPill({
    required this.rsvp,
    required this.selected,
    required this.onTap,
  });

  final Rsvp rsvp;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = rsvp.color;
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: Motion.duration(context, Motion.medium),
        curve: Motion.enter,
        decoration: ShapeDecoration(
          color: selected ? color : AppColors.card,
          shape: StadiumBorder(
            side: BorderSide(color: selected ? color : AppColors.border),
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              child: AnimatedDefaultTextStyle(
                duration: Motion.duration(context, Motion.medium),
                style: AppTextStyles.label.copyWith(
                  fontSize: 13,
                  color: selected ? Colors.white : AppColors.textPrimary,
                ),
                child: Text(
                  EventsStrings.rsvpAction(rsvp),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RsvpCounts extends StatelessWidget {
  const _RsvpCounts({required this.members});

  final List<EventMember> members;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final rsvp in const [Rsvp.yes, Rsvp.maybe, Rsvp.no, Rsvp.pending])
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: rsvp.color.withValues(alpha: 0.12),
              borderRadius: AppRadii.pillRadius,
            ),
            child: Text(
              '${members.where((m) => m.rsvp == rsvp).length} '
              '${EventsStrings.rsvpStatus(rsvp)}',
              style: AppTextStyles.label.copyWith(color: rsvp.color),
            ),
          ),
      ],
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.member});

  final EventMember member;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          MemberAvatar(member.userId),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                UserName(
                  member.userId,
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (member.isOwner)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft,
                      borderRadius: AppRadii.pillRadius,
                    ),
                    child: Text(
                      EventsStrings.owner,
                      style: AppTextStyles.label.copyWith(
                        color: AppColors.accent,
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          RsvpChip(rsvp: member.rsvp),
        ],
      ),
    );
  }
}
