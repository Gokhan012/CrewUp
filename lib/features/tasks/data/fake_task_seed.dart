import '../../events/domain/event.dart';
import '../domain/task.dart';

// Seeded users from fake_auth_seed.dart.
const _ece = 'user-1';
const _mert = 'user-2';
const _selin = 'user-3';
const _berk = 'user-4';

/// Tasks matching fake_event_seed.dart. "Film Gecesi" has none (to show the
/// template button). "Belgrad Ormanı Pikniği" has a duplicate item
/// (Mangal kömürü: Ece and Mert) and an unclaimed category (Yiyecek).
/// "Ev Partisi" is fully done.
List<Task> fakeSeedTasks(Event? Function(String eventId) findEvent) {
  final tasks = <Task>[];

  void add(
    String eventId,
    List<(String, TaskCategory, String creator, String? assignee, bool done)>
    items, {
    Map<int, String> notes = const {},
  }) {
    final event = findEvent(eventId);
    if (event == null) return;
    for (final (i, (title, category, creator, assignee, done))
        in items.indexed) {
      final created = event.createdAt.add(Duration(hours: 3, minutes: i));
      tasks.add(
        Task(
          id: 'task-${eventId.split('-').last}-${i + 1}',
          eventId: eventId,
          title: title,
          category: category,
          note: notes[i],
          createdBy: creator,
          assigneeId: assignee,
          done: done,
          doneAt: done ? created.add(const Duration(days: 1)) : null,
          createdAt: created,
        ),
      );
    }
  }

  const food = TaskCategory.food;
  const drinks = TaskCategory.drinks;
  const equipment = TaskCategory.equipment;
  const transport = TaskCategory.transport;
  const other = TaskCategory.other;

  // Belgrad Ormanı Pikniği (owner Ece).
  add(
    'event-1',
    [
      ('Mangal kömürü', equipment, _ece, _ece, false),
      ('Köfte ve tavuk', food, _ece, null, false),
      ('Ekmek', food, _ece, null, false),
      ('Meyve', food, _berk, null, false),
      ('Ayran ve su', drinks, _ece, _berk, true),
      ('Piknik örtüsü', equipment, _ece, _ece, true),
      ('Mangal Kömürü', equipment, _mert, _mert, false),
    ],
    notes: {0: '2 torba yeter', 1: 'Yaklaşık 2 kg'},
  );
  // Abant Kampı (owner Mert).
  add('event-2', [
    ('Çadır', equipment, _mert, _mert, true),
    ('Uyku tulumu ve mat', equipment, _mert, _selin, false),
    ('Kamp ocağı ve tüp', equipment, _mert, null, false),
    ('Akşam yemeği malzemeleri', food, _mert, _berk, false),
    ('Su', drinks, _selin, _selin, false),
    ('Araç ve yakıt', transport, _mert, _mert, false),
  ]);
  // Selin'in Doğum Günü (owner Selin; Mert answered "no").
  add('event-3', [
    ('Pasta', food, _selin, _selin, false),
    ('Süsleme ve balon', equipment, _selin, _ece, false),
    ('Meşrubat', drinks, _ece, _ece, false),
    ('Hediye', other, _selin, null, false),
    ('Fotoğraf makinesi', equipment, _mert, null, false),
  ]);
  // Ev Partisi (owner Mert; finished, everything done).
  add('event-5', [
    ('Cips ve kuruyemiş', food, _mert, _ece, true),
    ('Meşrubat', drinks, _mert, _berk, true),
    ('Hoparlör', equipment, _mert, _mert, true),
  ]);

  return tasks;
}
