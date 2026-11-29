import 'package:etkinlik_organizatoru/core/turkish_text.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task_templates.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task_warnings.dart';
import 'package:flutter_test/flutter_test.dart';

final _t0 = DateTime(2026, 11, 1);
var _n = 0;

Task _task(
  String title,
  TaskCategory category, {
  String? assignee,
  int order = 0,
}) => Task(
  id: 't${_n++}',
  eventId: 'e',
  title: title,
  category: category,
  createdBy: 'owner',
  assigneeId: assignee,
  createdAt: _t0.add(Duration(minutes: order)),
);

void main() {
  group('TaskDraft validation', () {
    TaskDraft draft(String title, [String? note]) =>
        TaskDraft(title: title, category: TaskCategory.food, note: note);

    test('title: required, 2 to 60 characters', () {
      expect(draft('  ').validate(), [TaskFieldError.titleRequired]);
      expect(draft('a').validate(), [TaskFieldError.titleTooShort]);
      expect(draft('Su').validate(), isEmpty);
      expect(draft('ç' * 60).validate(), isEmpty);
      expect(draft('ç' * 61).validate(), [TaskFieldError.titleTooLong]);
    });

    test('note up to 200; blank note becomes null', () {
      expect(draft('Su', 'a' * 200).validate(), isEmpty);
      expect(draft('Su', 'a' * 201).validate(), [TaskFieldError.noteTooLong]);
      expect(draft('Su', '   ').note, isNull);
      expect(draft('  Su  ').title, 'Su');
    });
  });

  group('taskWarnings', () {
    test('no tasks, no warnings', () {
      expect(taskWarnings(const []), isEmpty);
    });

    test('unclaimed category: tasks exist but none is assigned', () {
      final warnings = taskWarnings([
        _task('Köfte', TaskCategory.food),
        _task('Ekmek', TaskCategory.food),
        _task('Su', TaskCategory.drinks, assignee: 'u1'),
        _task('Mangal', TaskCategory.equipment),
      ]);
      expect(warnings, [
        const UnclaimedCategory(TaskCategory.food),
        const UnclaimedCategory(TaskCategory.equipment),
      ]);
    });

    test('one claimed task is enough for a category', () {
      expect(
        taskWarnings([
          _task('Köfte', TaskCategory.food),
          _task('Ekmek', TaskCategory.food, assignee: 'u1'),
        ]),
        isEmpty,
      );
    });

    test('duplicate item claimed by different people, all names listed', () {
      final warnings = taskWarnings([
        _task('Mangal Kömürü', TaskCategory.equipment, assignee: 'ece'),
        _task(
          'mangal  kömürü!',
          TaskCategory.equipment,
          assignee: 'mert',
          order: 1,
        ),
        _task('MANGAL KÖMÜRÜ', TaskCategory.other, assignee: 'selin', order: 2),
      ]);
      expect(warnings, [
        const DuplicateItem('Mangal Kömürü', ['ece', 'mert', 'selin']),
      ]);
    });

    test('same person twice is not a duplicate warning', () {
      expect(
        taskWarnings([
          _task('Su', TaskCategory.drinks, assignee: 'ece'),
          _task('su', TaskCategory.drinks, assignee: 'ece', order: 1),
        ]),
        isEmpty,
      );
    });

    test('unassigned duplicates are not a duplicate warning', () {
      final warnings = taskWarnings([
        _task('Su', TaskCategory.drinks, assignee: 'ece'),
        _task('Su', TaskCategory.drinks, order: 1),
        _task('Buz', TaskCategory.drinks, order: 2),
        _task('Buz', TaskCategory.drinks, order: 3),
      ]);
      expect(warnings.whereType<DuplicateItem>(), isEmpty);
    });

    test('only exact normalized matches count', () {
      expect(
        taskWarnings([
          _task('Su', TaskCategory.drinks, assignee: 'ece'),
          _task('Soda', TaskCategory.drinks, assignee: 'mert'),
          _task('Sular', TaskCategory.drinks, assignee: 'selin'),
        ]),
        isEmpty,
      );
    });

    test('deterministic order: categories first, then titles A-Z', () {
      final tasks = [
        _task('Su', TaskCategory.drinks, assignee: 'a'),
        _task('su', TaskCategory.drinks, assignee: 'b', order: 1),
        _task('Ayran', TaskCategory.drinks, assignee: 'a', order: 2),
        _task('ayran', TaskCategory.drinks, assignee: 'c', order: 3),
        _task('Hediye', TaskCategory.other, order: 4),
        _task('Köfte', TaskCategory.food, order: 5),
      ];
      final expected = [
        const UnclaimedCategory(TaskCategory.food),
        const UnclaimedCategory(TaskCategory.other),
        const DuplicateItem('Ayran', ['a', 'c']),
        const DuplicateItem('Su', ['a', 'b']),
      ];
      expect(taskWarnings(tasks), expected);
      expect(taskWarnings(tasks.reversed.toList()), expected);
    });
  });

  group('templates', () {
    test('every category except "diğer" has 6-10 unique tasks', () {
      for (final category in EventCategory.values) {
        final template = templateFor(category);
        if (category == EventCategory.other) {
          expect(template, isNull);
          continue;
        }
        expect(template, isNotNull, reason: '$category');
        expect(template!.tasks.length, inInclusiveRange(6, 10));
        final titles = template.tasks.map((t) => normalizeTitle(t.title));
        expect(titles.toSet(), hasLength(template.tasks.length));
        expect(template.budgetPerPerson.kurus, greaterThan(0));
      }
    });
  });
}
