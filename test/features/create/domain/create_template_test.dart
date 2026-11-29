import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_prefill.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_template.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

// Monday 23 Nov 2026, 10:00.
final _monday = DateTime(2026, 11, 23, 10);

void main() {
  group('templates', () {
    test('at least 10, unique ids, every category but "other" used', () {
      expect(createTemplates.length, greaterThanOrEqualTo(10));
      expect(
        createTemplates.map((t) => t.id).toSet(),
        hasLength(createTemplates.length),
      );
      expect(
        createTemplates.map((t) => t.category).toSet(),
        containsAll(EventCategory.values),
      );
    });

    test('every template passes the EventDraft and TaskDraft rules', () {
      for (final t in createTemplates) {
        final draft = EventDraft(
          title: t.title,
          description: t.description,
          category: t.category,
          budgetPerPerson: t.budgetPerPerson,
        );
        expect(draft.validate(), isEmpty, reason: t.id);
        expect(t.tasks, isNotEmpty, reason: t.id);
        for (final task in t.tasks) {
          expect(
            TaskDraft(title: task.title, category: task.category).validate(),
            isEmpty,
            reason: '${t.id}: ${task.title}',
          );
        }
        // No duplicate task titles within a template.
        expect(t.tasks.map((x) => x.title).toSet(), hasLength(t.tasks.length));
      }
    });

    test('budgets are whole kuruş, positive; 2-3 slots; sensible length', () {
      for (final t in createTemplates) {
        expect(t.budgetPerPerson.kurus, isA<int>());
        expect(t.budgetPerPerson > Money.zero, isTrue, reason: t.id);
        expect(t.slots.length, inInclusiveRange(2, 3), reason: t.id);
        expect(t.duration, greaterThan(Duration.zero));
        expect(t.taskTemplate.tasks, t.tasks);
      }
    });

    test('filter by query (Turkish case) and category', () {
      expect(
        filterTemplates(createTemplates, query: 'KAMP').map((t) => t.id),
        contains('weekend-camp'),
      );
      expect(
        filterTemplates(createTemplates, query: 'İLK YARDIM'),
        isEmpty, // tasks are not searched, only title and description
      );
      final movies = filterTemplates(
        createTemplates,
        category: EventCategory.movieNight,
      );
      expect(movies.map((t) => t.id), ['movie-night', 'series-marathon']);
      expect(
        filterTemplates(
          createTemplates,
          query: 'zzz',
          category: EventCategory.camp,
        ),
        isEmpty,
      );
    });
  });

  group('slot rules', () {
    test(
      '"Bu" is the next such weekday from today on, "Gelecek" a week later',
      () {
        expect(
          const SlotRule(DateTime.saturday, 19).resolve(_monday),
          DateTime(2026, 11, 28, 19),
        );
        expect(
          const SlotRule(DateTime.friday, 20, nextWeek: true).resolve(_monday),
          DateTime(2026, 12, 4, 20),
        );
        // Today counts, even if the hour has passed (skipped on create).
        expect(
          const SlotRule(DateTime.monday, 9).resolve(_monday),
          DateTime(2026, 11, 23, 9),
        );
        // Across a month end.
        expect(
          const SlotRule(
            DateTime.tuesday,
            18,
            minute: 30,
          ).resolve(DateTime(2026, 11, 30, 22)),
          DateTime(2026, 12, 1, 18, 30),
        );
      },
    );

    test('deterministic for an injected clock', () {
      for (final t in createTemplates) {
        for (final r in t.slots) {
          expect(r.resolve(_monday), r.resolve(_monday));
          expect(
            r.resolve(_monday).isBefore(_monday.add(const Duration(days: 14))),
            isTrue,
          );
        }
      }
    });
  });

  group('prefill', () {
    test('from a template: details, tasks and resolved slots', () {
      final t = createTemplates.firstWhere((x) => x.id == 'movie-night');
      final p = CreatePrefill.fromTemplate(t, _monday);
      expect(p.title, 'Film gecesi');
      expect(p.category, EventCategory.movieNight);
      expect(p.budgetPerPerson, t.budgetPerPerson);
      expect(p.tasks, t.tasks);
      expect(p.slots, [
        DateTime(2026, 11, 27, 21),
        DateTime(2026, 11, 28, 21),
        DateTime(2026, 12, 4, 21),
      ]);
      expect(p.inviteIds, isEmpty);
    });

    test('from a past event: details and tasks only, title marked new', () {
      final event = Event(
        id: 'e1',
        ownerId: 'u1',
        title: 'Ev Partisi',
        description: 'Müzik',
        location: 'Kadıköy',
        category: EventCategory.houseParty,
        inviteCode: 'ABC234',
        createdAt: _monday,
        status: EventStatus.finished,
        finishedAt: _monday,
        chosenOptionId: 'o1',
        chosenTime: _monday,
        budgetPerPerson: const Money.lira(300),
      );
      final tasks = [
        Task(
          id: 't1',
          eventId: 'e1',
          title: 'Buz',
          category: TaskCategory.drinks,
          createdBy: 'u2',
          assigneeId: 'u2',
          done: true,
          doneAt: _monday,
          createdAt: _monday,
        ),
      ];
      final p = CreatePrefill.fromPastEvent(event, tasks);
      expect(p.title, 'Ev Partisi (yeni)');
      expect(p.description, 'Müzik');
      expect(p.location, 'Kadıköy');
      expect(p.category, EventCategory.houseParty);
      expect(p.budgetPerPerson, const Money.lira(300));
      // Only title and category of each task: no assignee, not done.
      expect(p.tasks.single.title, 'Buz');
      expect(p.tasks.single.category, TaskCategory.drinks);
      // No chosen time, votes or invites.
      expect(p.slots, isEmpty);
      expect(p.inviteIds, isEmpty);
    });

    test('copy title stays within the limit', () {
      final long = 'A' * EventDraft.titleMax;
      final copy = CreatePrefill.copyTitle(long);
      expect(copy.length, EventDraft.titleMax);
      expect(copy.endsWith(CreatePrefill.copySuffix), isTrue);
      expect(EventDraft.validateTitle(copy), isNull);
      expect(CreatePrefill.copyTitle('  Piknik '), 'Piknik (yeni)');
    });
  });
}
