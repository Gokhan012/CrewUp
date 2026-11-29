import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_prefill.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_template.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_wizard.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/poll/domain/poll.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task_templates.dart';
import 'package:flutter_test/flutter_test.dart';

// Monday 23 Nov 2026, 10:00 (like TestBackend.now).
final _now = DateTime(2026, 11, 23, 10);

CreateTemplate _template(String id) =>
    createTemplates.firstWhere((t) => t.id == id);

void main() {
  group('steps', () {
    test('next validates the current step and keeps the data', () {
      var d = WizardDraft.scratch;
      d = d.next(now: _now).$1;
      expect(d.step, WizardStep.details);

      final (same, issues) = d.next(now: _now);
      expect(issues, [WizardIssue.titleRequired]);
      expect(same.step, WizardStep.details);

      d = d.copyWith(title: 'Pi');
      expect(d.next(now: _now).$2, [WizardIssue.titleTooShort]);
      d = d.copyWith(title: 'x' * 61);
      expect(d.next(now: _now).$2, [WizardIssue.titleTooLong]);
      d = d.copyWith(
        title: 'Piknik',
        description: 'a' * 501,
        location: 'b' * 101,
      );
      expect(d.next(now: _now).$2, [
        WizardIssue.descriptionTooLong,
        WizardIssue.locationTooLong,
      ]);

      d = d.copyWith(description: 'Mangal', location: 'Park');
      d = d.next(now: _now).$1;
      expect(d.step, WizardStep.time);
      expect(d.furthest, WizardStep.time);

      // Back keeps everything typed.
      d = d.back();
      expect(d.step, WizardStep.details);
      expect(d.title, 'Piknik');
      expect(d.location, 'Park');
      expect(d.furthest, WizardStep.time);
    });

    test('goTo jumps only to reached steps', () {
      final d = WizardDraft.scratch.next(now: _now).$1;
      expect(d.goTo(WizardStep.summary).step, WizardStep.details);
      expect(d.goTo(WizardStep.type).step, WizardStep.type);
    });

    test('time: options needed while the poll is on, none in the past', () {
      var d = WizardDraft.scratch.copyWith(step: WizardStep.time);
      expect(d.issues(WizardStep.time, now: _now), [WizardIssue.noTimeOptions]);
      expect(d.copyWith(pollEnabled: false).next(now: _now).$2, isEmpty);

      d = d.addOption(DateTime(2026, 11, 28, 19), now: _now).$1;
      expect(d.issues(WizardStep.time, now: _now), isEmpty);
      // The option passed while the wizard was open.
      expect(d.issues(WizardStep.time, now: DateTime(2026, 11, 29)), [
        WizardIssue.pastTimeOptions,
      ]);
    });

    test('people: the expected count stays within 1..100', () {
      const d = WizardDraft.scratch;
      expect(d.withParticipants(0).expectedParticipants, 1);
      expect(d.withParticipants(500).expectedParticipants, 100);
      expect(
        d
            .copyWith(expectedParticipants: 0)
            .issues(WizardStep.people, now: _now),
        [WizardIssue.participantsOutOfRange],
      );
    });

    test('tasks and budget follow the TaskDraft and Money rules', () {
      var d = WizardDraft.scratch.addTask('Ekmek', TaskCategory.food);
      expect(d.issues(WizardStep.tasks, now: _now), isEmpty);
      d = d.addTask('E', TaskCategory.food);
      expect(d.issues(WizardStep.tasks, now: _now), [WizardIssue.invalidTask]);
      d = d.removeTask(d.tasks.last.id).copyWith(budgetText: '12,345');
      expect(d.issues(WizardStep.tasks, now: _now), [
        WizardIssue.budgetInvalid,
      ]);
    });

    test('summary lists every issue; the first invalid step is found', () {
      final d = WizardDraft.scratch.copyWith(budgetText: 'abc');
      expect(d.firstInvalidStep(now: _now), WizardStep.details);
      expect(d.issues(WizardStep.summary, now: _now), [
        WizardIssue.titleRequired,
        WizardIssue.noTimeOptions,
        WizardIssue.budgetInvalid,
      ]);
      final ok = d.copyWith(
        title: 'Film gecesi',
        pollEnabled: false,
        budgetText: '',
      );
      expect(ok.firstInvalidStep(now: _now), isNull);
    });
  });

  group('time options', () {
    test('same rules as the poll: future, no duplicates, at most 10', () {
      var d = WizardDraft.scratch;
      expect(
        d.addOption(DateTime(2026, 11, 23, 9), now: _now).$2,
        TimeOptionError.inPast,
      );
      d = d.addOption(DateTime(2026, 11, 30, 20), now: _now).$1;
      d = d.addOption(DateTime(2026, 11, 28, 19, 0, 30), now: _now).$1;
      // Minute precision, sorted.
      expect(d.options, [
        DateTime(2026, 11, 28, 19),
        DateTime(2026, 11, 30, 20),
      ]);
      expect(
        d.addOption(DateTime(2026, 11, 28, 19), now: _now).$2,
        TimeOptionError.duplicate,
      );
      for (var i = 1; d.options.length < PollRules.maxOptions; i++) {
        d = d.addOption(DateTime(2026, 12, i, 12), now: _now).$1;
      }
      final (same, error) = d.addOption(DateTime(2026, 12, 20), now: _now);
      expect(error, TimeOptionError.tooMany);
      expect(same.options, hasLength(PollRules.maxOptions));
      expect(
        d.removeOption(DateTime(2026, 11, 28, 19)).options,
        hasLength(PollRules.maxOptions - 1),
      );
    });

    test('quick chips resolve with the clock; past ones are hidden', () {
      final labels = [
        for (final (rule, at) in quickSlots(_now)) (rule.weekday, at),
      ];
      expect(labels.first, (DateTime.friday, DateTime(2026, 11, 27, 20)));
      expect(labels.map((l) => l.$2), [
        DateTime(2026, 11, 27, 20),
        DateTime(2026, 11, 28, 19),
        DateTime(2026, 11, 29, 14),
        DateTime(2026, 12, 4, 20),
        DateTime(2026, 12, 5, 19),
        DateTime(2026, 12, 6, 14),
      ]);
      // Saturday 20:00: "Bu cumartesi 19:00" has passed.
      final saturday = DateTime(2026, 11, 28, 20);
      expect(
        quickSlots(saturday).map((s) => s.$2),
        isNot(contains(DateTime(2026, 11, 28, 19))),
      );
      expect(quickSlots(saturday).every((s) => s.$2.isAfter(saturday)), isTrue);
    });
  });

  group('prefill', () {
    test('a template fills title, tasks, future times and budget', () {
      final t = _template('weekend-camp');
      final d = WizardDraft.scratch
          .copyWith(inviteIds: ['user-2'], expectedParticipants: 6)
          .applyTemplate(t, _now);
      expect(d.templateId, 'weekend-camp');
      expect(d.category, EventCategory.camp);
      expect(d.title, t.title);
      expect(d.tasks.map((x) => x.title), t.tasks.map((x) => x.title));
      expect(d.options, [
        for (final rule in t.slots)
          if (rule.resolve(_now).isAfter(_now)) rule.resolve(_now),
      ]);
      expect(d.budget, t.budgetPerPerson);
      // What was chosen elsewhere stays.
      expect(d.inviteIds, ['user-2']);
      expect(d.expectedParticipants, 6);
    });

    test('"Boş başla" clears what a template filled in', () {
      final d = WizardDraft.scratch
          .copyWith(location: 'Moda')
          .applyTemplate(_template('movie-night'), _now)
          .startBlank(EventCategory.other);
      expect(d.templateId, isNull);
      expect(d.title, isEmpty);
      expect(d.tasks, isEmpty);
      expect(d.options, isEmpty);
      expect(d.budgetText, isEmpty);
      expect(d.location, 'Moda');
      expect(d.category, EventCategory.other);
    });

    test('a past event: details and tasks, starting on the details step', () {
      final event = Event(
        id: 'e',
        ownerId: 'user-1',
        title: 'Piknik',
        location: 'Belgrad',
        category: EventCategory.picnic,
        inviteCode: 'ABC234',
        createdAt: _now,
        budgetPerPerson: const Money(60000),
      );
      final d = WizardDraft.fromPrefill(
        CreatePrefill.fromPastEvent(event, [
          Task(
            id: 't',
            eventId: 'e',
            title: 'Ekmek',
            category: TaskCategory.food,
            createdBy: 'user-1',
            createdAt: _now,
          ),
        ]),
        now: _now,
        source: WizardSource.pastEvent,
      );
      expect(d.step, WizardStep.details);
      expect(d.title, 'Piknik (yeni)');
      expect(d.location, 'Belgrad');
      expect(d.tasks.single.title, 'Ekmek');
      expect(d.options, isEmpty);
      expect(d.budgetText, '600');
    });
  });

  group('budget estimate', () {
    test('per person × expected participants in integer kuruş', () {
      final d = WizardDraft.scratch.copyWith(
        budgetText: '1.250,50',
        expectedParticipants: 3,
      );
      expect(d.budget, const Money(125050));
      expect(d.estimatedTotal, const Money(375150));
      expect(WizardDraft.scratch.estimatedTotal, isNull);
      expect(d.toEventDraft().budgetPerPerson, const Money(125050));
    });
  });

  test('tasks: edit, reorder and remove keep their ids', () {
    var d = WizardDraft.scratch
        .addTask('Ekmek', TaskCategory.food)
        .addTask('Su', TaskCategory.drinks)
        .addTask('Çadır', TaskCategory.equipment, note: '  4 kişilik ');
    final ids = d.tasks.map((t) => t.id).toList();
    expect(ids.toSet(), hasLength(3));
    expect(d.tasks.last.note, '4 kişilik');

    d = d.moveTask(ids[2], -1);
    expect(d.tasks.map((t) => t.title), ['Ekmek', 'Çadır', 'Su']);
    expect(d.moveTask(ids[0], -1).tasks.first.id, ids[0]);
    d = d.updateTask(ids[0], 'Simit', TaskCategory.food, note: ' ');
    expect(d.tasks.first.title, 'Simit');
    expect(d.tasks.first.note, isNull);
    d = d.removeTask(ids[1]);
    expect(d.tasks.map((t) => t.id), [ids[0], ids[2]]);
  });

  test('hasContent: an untouched draft can be closed without asking', () {
    expect(WizardDraft.scratch.hasContent, isFalse);
    expect(WizardDraft.scratch.next(now: _now).$1.hasContent, isFalse);
    expect(WizardDraft.scratch.copyWith(title: 'A').hasContent, isTrue);
    expect(WizardDraft.scratch.toggleInvite('user-2').hasContent, isTrue);
    expect(
      WizardDraft.scratch
          .toggleInvite('user-2')
          .toggleInvite('user-2')
          .inviteIds,
      isEmpty,
    );
    expect(templateFor(EventCategory.picnic), isNotNull);
  });
}
