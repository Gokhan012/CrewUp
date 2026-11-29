import '../../../core/widgets/snack.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/motion.dart';
import '../../../core/formatters.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_state.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/events_strings.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../domain/poll.dart';
import '../domain/poll_failure.dart';
import 'poll_providers.dart';
import 'poll_strings.dart';

class PollScreen extends ConsumerWidget {
  const PollScreen({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    final event = ref.watch(eventProvider(eventId));
    final members = ref.watch(eventMembersProvider(eventId));
    final options = ref.watch(pollOptionsProvider(eventId));
    final votes = ref.watch(pollVotesProvider(eventId));
    final all = [event, members, options, votes];

    Widget body;
    if (all.any((v) => v.hasError)) {
      body = _Padded(
        ErrorState(
          message: EventsStrings.loadError,
          onRetry: () {
            ref.invalidate(eventProvider(eventId));
            ref.invalidate(eventMembersProvider(eventId));
            ref.invalidate(pollOptionsProvider(eventId));
            ref.invalidate(pollVotesProvider(eventId));
          },
        ),
      );
    } else if (all.any((v) => !v.hasValue)) {
      body = const SkeletonList(count: 3);
    } else if (event.requireValue == null ||
        !members.requireValue.any((m) => m.userId == userId)) {
      // Like RLS: only members see the poll.
      body = const _Padded(
        EmptyState(
          icon: Icons.event_busy_outlined,
          title: EventsStrings.notFound,
          message: EventsStrings.notFoundBody,
        ),
      );
    } else {
      body = _PollBody(
        event: event.requireValue!,
        userId: userId!,
        ranked: rankOptions(options.requireValue, votes.requireValue),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text(PollStrings.title)),
      body: SafeArea(child: body),
    );
  }
}

class _Padded extends StatelessWidget {
  const _Padded(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.all(20), child: child);
}

class _PollBody extends ConsumerStatefulWidget {
  const _PollBody({
    required this.event,
    required this.userId,
    required this.ranked,
  });

  final Event event;
  final String userId;
  final List<RankedOption> ranked;

  @override
  ConsumerState<_PollBody> createState() => _PollBodyState();
}

class _PollBodyState extends ConsumerState<_PollBody> {
  /// One poll action at a time; prevents double taps.
  bool _busy = false;

  bool get _isOwner => widget.event.isOwnedBy(widget.userId);
  bool get _isOpen => widget.event.chosenOptionId == null;

  Future<void> _run(Future<void> Function() action, {String? success}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted && success != null) showMessage(context, success);
    } catch (error) {
      if (mounted) {
        final failure = error is PollFailure
            ? error
            : UnknownPollFailure(error);
        showMessage(context, PollStrings.failure(failure));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addOption() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 730)),
      initialDate: today,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 19, minute: 0),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (time == null || !mounted) return;
    final startsAt = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    await _run(
      () => ref
          .read(pollRepositoryProvider)
          .addOption(widget.event.id, startsAt, userId: widget.userId),
      success: PollStrings.optionAdded,
    );
  }

  Future<void> _delete(RankedOption item) async {
    final ok = await showConfirmDialog(
      context,
      title: PollStrings.deleteTitle,
      body: PollStrings.deleteBody(formatEventTime(item.option.startsAt)),
      action: PollStrings.delete,
      cancel: PollStrings.cancel,
    );
    if (ok != true || !mounted) return;
    await _run(
      () => ref
          .read(pollRepositoryProvider)
          .deleteOption(item.option.id, userId: widget.userId),
    );
  }

  Future<void> _choose(RankedOption item) async {
    final ok = await showConfirmDialog(
      context,
      title: PollStrings.chooseTitle,
      body: PollStrings.chooseBody(formatEventTime(item.option.startsAt)),
      action: PollStrings.confirmChoose,
      cancel: PollStrings.cancel,
      destructive: false,
    );
    if (ok != true || !mounted) return;
    await _run(
      () => ref
          .read(pollRepositoryProvider)
          .chooseOption(widget.event.id, item.option.id, userId: widget.userId),
      success: PollStrings.timeChosen,
    );
  }

  Future<void> _clear() async {
    final ok = await showConfirmDialog(
      context,
      title: PollStrings.clearTitle,
      body: PollStrings.clearBody,
      action: PollStrings.confirmClear,
      cancel: PollStrings.cancel,
    );
    if (ok != true || !mounted) return;
    await _run(
      () => ref
          .read(pollRepositoryProvider)
          .clearChoice(widget.event.id, userId: widget.userId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final ranked = widget.ranked;
    // Chronological, so rows don't jump while voting; the leader is shown
    // by its badge only. On a closed poll the chosen option comes first.
    final byTime = [...ranked]
      ..sort((a, b) => a.option.startsAt.compareTo(b.option.startsAt));
    final items = [
      ...byTime.where((r) => r.option.id == event.chosenOptionId),
      ...byTime.where((r) => r.option.id != event.chosenOptionId),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        Text(event.title, style: AppTextStyles.headline),
        const SizedBox(height: 6),
        Text(
          !_isOpen
              ? PollStrings.closedHint
              : _isOwner
              ? PollStrings.ownerHint
              : PollStrings.memberHint,
          style: AppTextStyles.bodySecondary,
        ),
        const SizedBox(height: 16),
        if (!_isOpen && _isOwner) ...[
          OutlinedButton.icon(
            onPressed: _busy ? null : _clear,
            icon: const Icon(Icons.undo_rounded),
            label: const Text(PollStrings.clearChoice),
          ),
          const SizedBox(height: 16),
        ],
        if (items.isEmpty)
          EmptyState(
            icon: Icons.event_note_outlined,
            message: _isOwner
                ? PollStrings.emptyOwner
                : PollStrings.emptyMember,
          ),
        for (final item in items) ...[
          _OptionCard(
            key: ValueKey(item.option.id),
            item: item,
            isOpen: _isOpen,
            isChosen: item.option.id == event.chosenOptionId,
            isOwner: _isOwner,
            myVote: item.hasVoteFrom(widget.userId),
            enabled: !_busy,
            onToggleVote: () => _run(
              () => ref
                  .read(pollRepositoryProvider)
                  .toggleVote(item.option.id, userId: widget.userId),
            ),
            onChoose: () => _choose(item),
            onDelete: () => _delete(item),
          ),
          const SizedBox(height: 12),
        ],
        if (_isOpen && _isOwner) ...[
          const SizedBox(height: 8),
          GradientButton(
            label: PollStrings.addOption,
            isLoading: _busy,
            showArrow: false,
            onPressed: _addOption,
          ),
        ],
      ],
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    super.key,
    required this.item,
    required this.isOpen,
    required this.isChosen,
    required this.isOwner,
    required this.myVote,
    required this.enabled,
    required this.onToggleVote,
    required this.onChoose,
    required this.onDelete,
  });

  final RankedOption item;
  final bool isOpen;
  final bool isChosen;
  final bool isOwner;
  final bool myVote;
  final bool enabled;
  final VoidCallback onToggleVote;
  final VoidCallback onChoose;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final badge = isChosen
        ? (PollStrings.chosenBadge, AppColors.tileGreen)
        : isOpen && item.isLeader
        ? (PollStrings.leader, AppColors.tileOrange)
        : null;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadii.cardRadius,
        boxShadow: AppShadows.soft,
        border: isChosen
            ? Border.all(color: AppColors.tileGreen, width: 2)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatEventTime(item.option.startsAt),
                      style: AppTextStyles.title.copyWith(fontSize: 16),
                    ),
                    const SizedBox(height: 6),
                    // Wraps the avatars below the count when space is short.
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          PollStrings.voteCount(item.voteCount),
                          style: AppTextStyles.bodySecondary,
                        ),
                        AvatarStack(userIds: item.voterIds, max: 4),
                      ],
                    ),
                  ],
                ),
              ),
              AnimatedSwitcher(
                duration: Motion.duration(context, Motion.medium),
                switchInCurve: Motion.enter,
                switchOutCurve: Motion.exit,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(scale: animation, child: child),
                ),
                child: badge == null
                    ? const SizedBox.shrink(key: ValueKey('no-badge'))
                    : Container(
                        key: ValueKey(badge.$1),
                        margin: const EdgeInsets.only(left: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: badge.$2.withValues(alpha: 0.15),
                          borderRadius: AppRadii.pillRadius,
                        ),
                        child: Text(
                          badge.$1,
                          style: AppTextStyles.label.copyWith(color: badge.$2),
                        ),
                      ),
              ),
              if (isOpen)
                IconButton(
                  tooltip: myVote
                      ? PollStrings.removeMyVote
                      : PollStrings.myVote,
                  iconSize: 32,
                  color: myVote ? AppColors.tileGreen : AppColors.border,
                  icon: AnimatedSwitcher(
                    duration: Motion.duration(context, Motion.short),
                    transitionBuilder: (child, animation) =>
                        ScaleTransition(scale: animation, child: child),
                    child: Icon(
                      myVote
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      key: ValueKey(myVote),
                    ),
                  ),
                  onPressed: enabled ? onToggleVote : null,
                ),
            ],
          ),
          if (isOpen && isOwner)
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: PollStrings.deleteOption,
                  icon: const Icon(Icons.delete_outline_rounded),
                  color: AppColors.textSecondary,
                  onPressed: enabled ? onDelete : null,
                ),
                TextButton.icon(
                  onPressed: enabled ? onChoose : null,
                  icon: const Icon(Icons.event_available_rounded),
                  label: const Text(PollStrings.choose),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
