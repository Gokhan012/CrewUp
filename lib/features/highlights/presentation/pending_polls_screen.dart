import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../../poll/presentation/poll_providers.dart';
import '../domain/pending_polls.dart';
import 'highlight_page.dart';
import 'highlights_providers.dart';
import 'highlights_strings.dart';

/// "Oylamalar": open time polls where I haven't voted yet; a card opens
/// the event's poll.
class PendingPollsScreen extends ConsumerWidget {
  const PendingPollsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return HighlightPage<List<PendingPoll>>(
      title: HighlightsStrings.pollsTitle,
      value: ref.watch(pendingPollsProvider),
      onRetry: () {
        ref.invalidate(myEventsProvider);
        ref.invalidate(pollOptionsProvider);
        ref.invalidate(pollVotesProvider);
      },
      children: (polls) => [
        if (polls.isEmpty)
          const EmptyState(
            icon: Icons.how_to_vote_outlined,
            message: HighlightsStrings.noPolls,
          ),
        for (final poll in polls) ...[
          EventCard(
            key: ValueKey('pending-poll-${poll.event.id}'),
            event: poll.event,
            onTap: () => context.push(AppRoutes.eventPoll(poll.event.id)),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.accent,
            ),
            footer: IconLine(
              icon: Icons.how_to_vote_outlined,
              text: HighlightsStrings.options(poll.optionCount),
              color: AppColors.accent,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}
