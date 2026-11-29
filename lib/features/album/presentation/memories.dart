import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/clock.dart';
import '../../../core/formatters.dart';
import '../../../core/relative_time.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_state.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../domain/memories.dart';
import '../domain/photo.dart';
import 'album_providers.dart';
import 'album_screen.dart';
import 'album_strings.dart';
import 'photo_image.dart';

/// Home "Anılar" row as in 03-ana-sayfa.png; hidden without recent photos.
class MemoriesRow extends ConsumerWidget {
  const MemoriesRow({super.key, required this.header});

  /// Section header built by the home screen (icon, title, "Tüm Anılar").
  final Widget header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(myPhotosProvider).value ?? const [];
    final stories = recentStories(photos, ref.watch(clockProvider)());
    if (stories.isEmpty) return const SizedBox.shrink();
    final seen = ref.watch(seenStoriesProvider);
    final firstUnseen = stories.where((s) => !seen.contains(s.key)).firstOrNull;

    return Column(
      key: const Key('home-memories'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        SizedBox(
          height: 170,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: stories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) => _StoryCard(
              key: ValueKey('story-${stories[i].key}'),
              story: stories[i],
              highlighted: stories[i] == firstUnseen,
              onTap: () {
                ref.read(seenStoriesProvider.notifier).markSeen(stories[i].key);
                openViewer(context, stories[i].eventId, stories[i].photos, 0);
              },
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _StoryCard extends ConsumerWidget {
  const _StoryCard({
    super.key,
    required this.story,
    required this.highlighted,
    required this.onTap,
  });

  final PhotoStory story;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name =
        ref.watch(profileProvider(story.uploaderId)).value?.firstName ?? '';
    final now = ref.watch(clockProvider)();
    final eventTitle =
        ref.watch(eventProvider(story.eventId)).value?.title ?? '';
    return Semantics(
      button: true,
      label: AlbumStrings.storySemantics(
        eventTitle,
        name,
        formatShortDate(story.latest.createdAt),
      ),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 112,
          decoration: BoxDecoration(
            borderRadius: AppRadii.cardRadius,
            border: Border.all(
              color: highlighted ? AppColors.primaryCyan : Colors.transparent,
              width: 3,
            ),
            boxShadow: AppShadows.soft,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.card - 3),
            child: Stack(
              fit: StackFit.expand,
              children: [
                PhotoImage(photo: story.latest, thumbnail: true),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xB3000000)],
                      stops: [0.45, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 6,
                  bottom: 8,
                  child: Row(
                    children: [
                      MemberAvatar(story.uploaderId, size: 28, border: true),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.label.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              relativeTime(story.latest.createdAt, now),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.label.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

/// "Tüm Anılar": my events that have photos, with cover and count.
class MemoriesScreen extends ConsumerWidget {
  const MemoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photosValue = ref.watch(myPhotosProvider);
    final eventsValue = ref.watch(myEventsProvider);
    final photos = photosValue.value;
    final events = eventsValue.value;

    Widget body;
    if ([photosValue, eventsValue].any((v) => v.hasError && !v.hasValue)) {
      body = Padding(
        key: const ValueKey('memories-error'),
        padding: AppSpacing.screenPadding,
        child: ErrorState(
          message: AlbumStrings.loadError,
          onRetry: () {
            ref.invalidate(myPhotosProvider);
            ref.invalidate(myEventsProvider);
          },
        ),
      );
    } else if (photos == null || events == null) {
      body = const SkeletonList(count: 3);
    } else {
      final byEvent = <String, List<Photo>>{};
      for (final photo in photos) {
        byEvent.putIfAbsent(photo.eventId, () => []).add(photo);
      }
      final items = [
        for (final e in events)
          if (byEvent[e.event.id] case final list?) (e.event, list),
      ]..sort((a, b) => b.$2.first.createdAt.compareTo(a.$2.first.createdAt));
      body = items.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: EmptyState(
                icon: Icons.photo_library_outlined,
                message: AlbumStrings.noMemories,
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                for (final (event, list) in items) ...[
                  AppCard(
                    onTap: () => context.push(AppRoutes.eventAlbum(event.id)),
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        SizedBox.square(
                          dimension: 72,
                          child: ClipRRect(
                            borderRadius: AppRadii.tileRadius,
                            // newest first: the cover is the latest
                            child: PhotoImage(
                              photo: list.first,
                              thumbnail: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                event.title,
                                style: AppTextStyles.title.copyWith(
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                AlbumStrings.photoCount(list.length),
                                style: AppTextStyles.bodySecondary,
                              ),
                            ],
                          ),
                        ),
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
    return Scaffold(
      appBar: AppBar(title: const Text(AlbumStrings.allMemories)),
      body: body,
    );
  }
}
