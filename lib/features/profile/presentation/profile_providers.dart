import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/capabilities.dart';
import '../../events/presentation/events_providers.dart';
import '../../friends/presentation/friends_providers.dart';
import '../../highlights/presentation/highlights_providers.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../domain/profile_stats.dart';
import 'avatar_picker.dart';

final avatarPickerProvider = Provider<AvatarPicker>(
  (ref) => ImagePickerAvatarPicker(),
);

/// The visible stats with their counts. A source whose capability is off
/// is never read.
final profileStatsProvider =
    Provider.autoDispose<AsyncValue<Map<ProfileStat, int>>>((ref) {
      final can = ref.watch(capabilitiesProvider);
      final events = ref.watch(myEventsProvider);
      final tasks = can.tasks ? ref.watch(myTasksProvider) : null;
      final friends = can.friends ? ref.watch(friendsOverviewProvider) : null;
      final sources = <AsyncValue<Object?>>[events, ?tasks, ?friends];
      for (final s in sources) {
        if (s.hasError && !s.hasValue) {
          return AsyncError(s.error!, s.stackTrace ?? StackTrace.empty);
        }
      }
      if (sources.any((s) => !s.hasValue)) return const AsyncLoading();
      return AsyncData({
        for (final stat in visibleProfileStats(can))
          stat: switch (stat) {
            ProfileStat.events => events.requireValue.length,
            ProfileStat.owned => ownedEventCount(events.requireValue),
            ProfileStat.doneTasks => doneTaskCount(tasks!.requireValue),
            ProfileStat.friends => friends!.requireValue.friends.length,
          },
      });
    });

/// "Tekrar dene" of the stats row.
void retryProfileStats(WidgetRef ref) {
  final can = ref.read(capabilitiesProvider);
  ref.invalidate(myEventsProvider);
  if (can.tasks) ref.invalidate(tasksProvider);
  if (can.friends) ref.invalidate(friendsOverviewProvider);
}
