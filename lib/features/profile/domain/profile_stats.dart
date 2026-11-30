import '../../../core/capabilities.dart';
import '../../events/domain/event_member.dart';
import '../../highlights/domain/my_tasks.dart';

enum ProfileStat { events, owned, doneTasks, friends }

List<ProfileStat> visibleProfileStats(Capabilities can) => [
  ProfileStat.events,
  ProfileStat.owned,
  if (can.tasks) ProfileStat.doneTasks,
  if (can.friends) ProfileStat.friends,
];

int ownedEventCount(List<MyEvent> events) =>
    events.where((e) => e.membership.isOwner).length;

int doneTaskCount(List<EventTasks> tasks) =>
    tasks.fold(0, (sum, e) => sum + e.tasks.where((t) => t.done).length);
