import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/clock.dart';
import '../../../core/widgets/app_card.dart';
import '../../events/presentation/event_styles.dart';
import '../../events/presentation/events_providers.dart';
import 'memory_stories_strings.dart';

/// Home cards for my events that finished in the last [window], newest
/// first; nothing when there are none.
class MemoryStoriesReadyCards extends ConsumerWidget {
  const MemoryStoriesReadyCards({super.key});

  static const window = Duration(days: 14);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(myEventsProvider).value ?? const [];
    final now = ref.watch(clockProvider)();
    final ready = [
      for (final e in events)
        if (e.event.finishedTime(now) case final finished?
            when !finished.isBefore(now.subtract(window)))
          (e.event, finished),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    if (ready.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        for (final (event, _) in ready)
          Padding(
            key: ValueKey('stories-ready-${event.id}'),
            padding: const EdgeInsets.only(bottom: 16),
            child: AppCard(
              gradient: AppGradients.memoryStories[1],
              padding: const EdgeInsets.all(16),
              onTap: () => context.push(AppRoutes.eventMemoryStories(event.id)),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      event.category.icon,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          MemoryStoriesStrings.readyHeadline,
                          style: AppTextStyles.title.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          MemoryStoriesStrings.readyBody(event.title),
                          style: AppTextStyles.bodySecondary.copyWith(
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.play_circle_fill_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
