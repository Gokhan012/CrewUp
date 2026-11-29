import '../../../core/money.dart';
import '../../events/domain/event.dart';
import 'task.dart';

class TemplateTask {
  const TemplateTask(this.title, this.category);

  final String title;
  final TaskCategory category;
}

/// Preset tasks and an estimated budget per person for an event category.
class EventTemplate {
  const EventTemplate({
    required this.category,
    required this.budgetPerPerson,
    required this.tasks,
  });

  final EventCategory category;
  final Money budgetPerPerson;
  final List<TemplateTask> tasks;
}

/// The template of [category], or null ("Diğer" has none).
EventTemplate? templateFor(EventCategory category) {
  for (final template in eventTemplates) {
    if (template.category == category) return template;
  }
  return null;
}

// Budgets are rough 2026 Turkish prices per person for a group of 4-8
// (food and drinks bought together, shared gear not counted).
const eventTemplates = [
  EventTemplate(
    category: EventCategory.picnic,
    budgetPerPerson: Money.lira(600),
    tasks: [
      TemplateTask('Mangal ve mangal kömürü', TaskCategory.equipment),
      TemplateTask('Köfte ve tavuk', TaskCategory.food),
      TemplateTask('Ekmek', TaskCategory.food),
      TemplateTask('Salata malzemeleri', TaskCategory.food),
      TemplateTask('Meyve', TaskCategory.food),
      TemplateTask('Ayran ve su', TaskCategory.drinks),
      TemplateTask('Meşrubat', TaskCategory.drinks),
      TemplateTask('Piknik örtüsü', TaskCategory.equipment),
      TemplateTask('Tabak, bardak, peçete', TaskCategory.equipment),
      TemplateTask('Çöp poşeti', TaskCategory.other),
    ],
  ),
  EventTemplate(
    category: EventCategory.camp,
    budgetPerPerson: Money.lira(1500),
    tasks: [
      TemplateTask('Çadır', TaskCategory.equipment),
      TemplateTask('Uyku tulumu ve mat', TaskCategory.equipment),
      TemplateTask('Kamp ocağı ve tüp', TaskCategory.equipment),
      TemplateTask('Fener ve yedek pil', TaskCategory.equipment),
      TemplateTask('Kahvaltılık', TaskCategory.food),
      TemplateTask('Akşam yemeği malzemeleri', TaskCategory.food),
      TemplateTask('Su', TaskCategory.drinks),
      TemplateTask('Çay ve kahve', TaskCategory.drinks),
      TemplateTask('İlk yardım çantası', TaskCategory.other),
      TemplateTask('Araç ve yakıt', TaskCategory.transport),
    ],
  ),
  EventTemplate(
    category: EventCategory.birthday,
    budgetPerPerson: Money.lira(700),
    tasks: [
      TemplateTask('Pasta', TaskCategory.food),
      TemplateTask('Mum ve kibrit', TaskCategory.equipment),
      TemplateTask('Süsleme ve balon', TaskCategory.equipment),
      TemplateTask('Hediye', TaskCategory.other),
      TemplateTask('Atıştırmalık', TaskCategory.food),
      TemplateTask('Meşrubat', TaskCategory.drinks),
      TemplateTask('Tabak, bardak, peçete', TaskCategory.equipment),
      TemplateTask('Hoparlör', TaskCategory.equipment),
    ],
  ),
  EventTemplate(
    category: EventCategory.houseParty,
    budgetPerPerson: Money.lira(800),
    tasks: [
      TemplateTask('Cips ve kuruyemiş', TaskCategory.food),
      TemplateTask('Pizza', TaskCategory.food),
      TemplateTask('Meşrubat', TaskCategory.drinks),
      TemplateTask('Buz', TaskCategory.drinks),
      TemplateTask('Hoparlör', TaskCategory.equipment),
      TemplateTask('Tabak, bardak, peçete', TaskCategory.equipment),
      TemplateTask('Masa oyunları', TaskCategory.other),
      TemplateTask('Çöp poşeti', TaskCategory.other),
    ],
  ),
  EventTemplate(
    category: EventCategory.movieNight,
    budgetPerPerson: Money.lira(350),
    tasks: [
      TemplateTask('Patlamış mısır', TaskCategory.food),
      TemplateTask('Cips ve çikolata', TaskCategory.food),
      TemplateTask('Meşrubat', TaskCategory.drinks),
      TemplateTask('Projeksiyon veya ekran', TaskCategory.equipment),
      TemplateTask('Battaniye ve minder', TaskCategory.equipment),
      TemplateTask('Film listesi', TaskCategory.other),
    ],
  ),
];
