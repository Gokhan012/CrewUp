import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show ProviderListenable, ProviderOrFamily;
import 'package:share_plus/share_plus.dart';

import '../../album/presentation/album_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/presentation/events_providers.dart';
import '../../expenses/presentation/expenses_providers.dart';
import '../../poll/presentation/poll_providers.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../domain/memory_stories_stats.dart';

final memoryStoryAnimationsProvider = Provider<bool>((ref) => true);

class MemoryStoryImage {
  const MemoryStoryImage(this.file, this.name);

  final XFile file;
  final String name;
}

final memoryStorySharerProvider =
    Provider<Future<void> Function(List<MemoryStoryImage>)>(
      (ref) => (images) async {
        await SharePlus.instance.share(
          ShareParams(
            files: [for (final i in images) i.file],
            fileNameOverrides: [for (final i in images) i.name],
          ),
        );
      },
    );

final memoryStoriesStatsProvider = Provider.autoDispose
    .family<MemoryStoriesStats?, String>((ref, eventId) {
      final event = ref.watch(eventProvider(eventId)).value;
      final members = ref.watch(eventMembersProvider(eventId)).value;
      final options = ref.watch(pollOptionsProvider(eventId)).value;
      final votes = ref.watch(pollVotesProvider(eventId)).value;
      final tasks = ref.watch(tasksProvider(eventId)).value;
      final expenses = ref.watch(expensesProvider(eventId)).value;
      final settlements = ref.watch(settlementsProvider(eventId)).value;
      final photos = ref.watch(eventPhotosProvider(eventId)).value;
      if (event == null ||
          members == null ||
          options == null ||
          votes == null ||
          tasks == null ||
          expenses == null ||
          settlements == null ||
          photos == null) {
        return null;
      }
      final ids = {
        for (final m in members) m.userId,
        for (final e in expenses) e.expense.payerId,
        for (final p in photos) p.uploaderId,
        for (final t in tasks) ?t.assigneeId,
      };
      final names = <String, String>{};
      for (final id in ids) {
        final profile = ref.watch(profileProvider(id)).value;
        if (profile != null) names[id] = profile.firstName;
      }
      return buildMemoryStoriesStats(
        event: event,
        members: members,
        firstNames: names,
        options: options,
        votes: votes,
        tasks: tasks,
        expenses: expenses,
        settlements: settlements,
        photos: photos,
      );
    });

List<ProviderListenable<AsyncValue<Object?>>> _memoryStorySources(
  String eventId,
) => [
  eventProvider(eventId),
  eventMembersProvider(eventId),
  pollOptionsProvider(eventId),
  pollVotesProvider(eventId),
  tasksProvider(eventId),
  expensesProvider(eventId),
  settlementsProvider(eventId),
  eventPhotosProvider(eventId),
];

final memoryStoriesFailedProvider = Provider.autoDispose.family<bool, String>(
  (ref, eventId) =>
      _memoryStorySources(eventId)
          .map(ref.watch)
          .any((v) => v.hasError && !v.hasValue),
);

void retryMemoryStories(WidgetRef ref, String eventId) {
  for (final source in _memoryStorySources(eventId)) {
    ref.invalidate(source as ProviderOrFamily);
  }
}
