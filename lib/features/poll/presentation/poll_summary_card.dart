import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_card.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/formatters.dart';
import '../../events/domain/event.dart';
import '../domain/poll.dart';
import 'poll_providers.dart';
import 'poll_strings.dart';

/// "Zaman Oylaması" card on the event detail; opens the poll screen.
class PollSummaryCard extends ConsumerWidget {
  const PollSummaryCard({super.key, required this.event});

  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = ref.watch(pollOptionsProvider(event.id)).value ?? const [];
    final votes = ref.watch(pollVotesProvider(event.id)).value ?? const [];
    final ranked = rankOptions(options, votes);
    final leader = ranked.where((r) => r.isLeader).firstOrNull;
    final chosenTime = event.chosenTime;
    void open() => context.push(AppRoutes.eventPoll(event.id));

    return AppCard(
      onTap: open,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            chosenTime != null
                ? Icons.check_circle_rounded
                : Icons.how_to_vote_outlined,
            size: 32,
            color: chosenTime != null ? AppColors.tileGreen : AppColors.accent,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(PollStrings.title, style: AppTextStyles.title),
                const SizedBox(height: 4),
                if (chosenTime != null) ...[
                  const Text(
                    PollStrings.chosen,
                    style: AppTextStyles.bodySecondary,
                  ),
                  Text(
                    formatEventTime(chosenTime),
                    style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ] else ...[
                  Text(
                    options.isEmpty
                        ? PollStrings.noOptions
                        : PollStrings.optionCount(options.length),
                    style: AppTextStyles.bodySecondary,
                  ),
                  if (options.isNotEmpty)
                    Text(
                      leader == null
                          ? PollStrings.noVotes
                          : PollStrings.leading(
                              formatEventTime(leader.option.startsAt),
                              leader.voteCount,
                            ),
                      style: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (chosenTime == null)
            FilledButton(
              onPressed: open,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                shape: const StadiumBorder(),
              ),
              child: const Text(PollStrings.vote),
            )
          else
            const Icon(Icons.chevron_right_rounded, color: AppColors.accent),
        ],
      ),
    );
  }
}
