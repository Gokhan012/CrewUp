import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/capabilities.dart';
import '../../../core/clock.dart';
import '../../../core/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../album/presentation/album_strings.dart';
import '../../events/domain/event_member.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../../memory_stories/presentation/memory_stories_strings.dart';
import '../domain/my_memories.dart';
import 'highlight_page.dart';
import 'highlights_strings.dart';

/// "Anılarım": my finished events with shortcuts to their memory stories
/// and album (each only where that feature is available).
class MyMemoriesScreen extends ConsumerWidget {
  const MyMemoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final can = ref.watch(capabilitiesProvider);
    final now = ref.watch(clockProvider)();
    return HighlightPage<List<MyEvent>>(
      title: HighlightsStrings.memoriesTitle,
      value: ref.watch(myEventsProvider),
      onRetry: () => ref.invalidate(myEventsProvider),
      children: (all) {
        final events = finishedEvents(all, now);
        return [
          if (events.isEmpty)
            const EmptyState(
              icon: Icons.auto_awesome_outlined,
              message: HighlightsStrings.noMemories,
            ),
          for (final event in events) ...[
            EventCard(
              key: ValueKey('memory-${event.id}'),
              event: event,
              onTap: () => context.push(AppRoutes.event(event.id)),
              footer: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  IconLine(
                    icon: Icons.flag_outlined,
                    text: HighlightsStrings.finishedOn(
                      formatShortDate(event.finishedTime(now)!),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      if (can.memoryStories)
                        FilledButton.icon(
                          key: ValueKey('memory-stories-${event.id}'),
                          onPressed: () => context.push(
                            AppRoutes.eventMemoryStories(event.id),
                          ),
                          icon: const Icon(Icons.auto_awesome_rounded),
                          label: const Text(MemoryStoriesStrings.title),
                        ),
                      if (can.album)
                        OutlinedButton.icon(
                          key: ValueKey('memory-album-${event.id}'),
                          onPressed: () =>
                              context.push(AppRoutes.eventAlbum(event.id)),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text(AlbumStrings.album),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ];
      },
    );
  }
}
