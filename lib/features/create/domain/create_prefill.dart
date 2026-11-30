import '../../../core/money.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_draft.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/domain/task_templates.dart';
import 'create_template.dart';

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

  factory CreatePrefill.fromTemplate(CreateTemplate template, DateTime now) =>
      CreatePrefill(
        title: template.title,
        category: template.category,
        description: template.description,
        budgetPerPerson: template.budgetPerPerson,
        tasks: template.tasks,
        slots: [for (final rule in template.slots) rule.resolve(now)],
      );

  factory CreatePrefill.fromPastEvent(Event event, List<Task> tasks) =>
      CreatePrefill(
        title: copyTitle(event.title),
        category: event.category,
        description: event.description,
        location: event.location,
        budgetPerPerson: event.budgetPerPerson,
        tasks: [for (final t in tasks) TemplateTask(t.title, t.category)],
      );

  factory CreatePrefill.withFriends(List<String> friendIds) =>
      CreatePrefill(inviteIds: friendIds);

  static const copySuffix = ' (yeni)';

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

  final List<DateTime> slots;

  final List<String> inviteIds;
}
