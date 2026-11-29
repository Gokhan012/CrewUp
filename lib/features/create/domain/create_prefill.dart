import '../../../core/money.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_draft.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/domain/task_templates.dart';
import 'create_template.dart';

/// What the create form starts with when opened from "Oluştur", and what
/// is added after the event exists: template tasks, poll options and (fake
/// mode only) invited friends.
class CreatePrefill {
  const CreatePrefill({
    this.title = '',
    this.category = EventCategory.picnic,
    this.description,
    this.location,
    this.budgetPerPerson,
    this.tasks = const [],
    this.slots = const [],
    this.inviteIds = const [],
  });

  /// From a "Hızlı başlat" template; [now] resolves the suggested slots.
  factory CreatePrefill.fromTemplate(CreateTemplate template, DateTime now) =>
      CreatePrefill(
        title: template.title,
        category: template.category,
        description: template.description,
        budgetPerPerson: template.budgetPerPerson,
        tasks: template.tasks,
        slots: [for (final rule in template.slots) rule.resolve(now)],
      );

  /// From one of my past events: its details with " (yeni)" added to the
  /// title, and its tasks as new, unassigned, not-done tasks. Votes,
  /// expenses, photos, members and the chosen time are not copied.
  factory CreatePrefill.fromPastEvent(Event event, List<Task> tasks) =>
      CreatePrefill(
        title: copyTitle(event.title),
        category: event.category,
        description: event.description,
        location: event.location,
        budgetPerPerson: event.budgetPerPerson,
        tasks: [for (final t in tasks) TemplateTask(t.title, t.category)],
      );

  /// Starts an event with these friends marked to invite.
  factory CreatePrefill.withFriends(List<String> friendIds) =>
      CreatePrefill(inviteIds: friendIds);

  static const copySuffix = ' (yeni)';

  /// "[title] (yeni)", shortened so it stays within the title limit.
  static String copyTitle(String title) {
    final runes = title.trim().runes.toList();
    const room = EventDraft.titleMax - copySuffix.length;
    final base = runes.length <= room
        ? title.trim()
        : String.fromCharCodes(runes.take(room)).trimRight();
    return '$base$copySuffix';
  }

  final String title;
  final EventCategory category;
  final String? description;
  final String? location;
  final Money? budgetPerPerson;
  final List<TemplateTask> tasks;

  /// Candidate start times for the poll; past ones are skipped on create.
  final List<DateTime> slots;

  /// Friends to add as pending members after creating (fake mode only).
  final List<String> inviteIds;
}
