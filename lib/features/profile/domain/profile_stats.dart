import '../../../core/capabilities.dart';
import '../../events/domain/event_member.dart';
import '../../highlights/domain/my_tasks.dart';

/// The numbers on the profile screen, in display order.
enum ProfileStat { events, owned, doneTasks, friends }

/// The stats whose data source exists in the current mode.
List<ProfileStat> visibleProfileStats(Capabilities can) => [
  ProfileStat.events,
  ProfileStat.owned,
  if (can.tasks) ProfileStat.doneTasks,
  if (can.friends) ProfileStat.friends,
];

/// How many of [events] I own.
int ownedEventCount(List<MyEvent> events) =>
    events.where((e) => e.membership.isOwner).length;

/// How many tasks assigned to me are done.
int doneTaskCount(List<EventTasks> tasks) =>
    tasks.fold(0, (sum, e) => sum + e.tasks.where((t) => t.done).length);
