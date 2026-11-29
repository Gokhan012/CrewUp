import 'package:etkinlik_organizatoru/core/capabilities.dart';
import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_prefill.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_template.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_wizard.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_wizard_controller.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:etkinlik_organizatoru/features/poll/domain/poll.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_app.dart';

// The wizard's one Riverpod controller and the create path it uses.

Future<(ProviderContainer, TestBackend)> _container() async {
  final backend = TestBackend();
  await backend.auth.signIn(email: 'ece@ornek.com', password: fakeSeedPassword);
  final container = ProviderContainer(overrides: backend.overrides);
  addTearDown(container.dispose);
  return (container, backend);
}

void main() {
  test('start, next/back keep the data, discard drops the draft', () async {
    final (c, _) = await _container();
    final wizard = c.read(createWizardProvider.notifier);
    expect(c.read(createWizardProvider), isNull);

    wizard.startScratch();
    expect(wizard.next(), isEmpty);
    expect(wizard.next(), [WizardIssue.titleRequired]);
    wizard.update((d) => d.copyWith(title: 'Piknik', location: 'Park'));
    expect(wizard.next(), isEmpty);
    expect(c.read(createWizardProvider)!.step, WizardStep.time);
    wizard.back();
    expect(c.read(createWizardProvider)!.title, 'Piknik');
    expect(c.read(createWizardProvider)!.location, 'Park');

    // Kept while the app lives (the provider is not auto-disposed).
    await Future<void>.delayed(Duration.zero);
    expect(c.read(createWizardProvider)!.hasContent, isTrue);
    wizard.discard();
    expect(c.read(createWizardProvider), isNull);
  });

  test('switching the signed-in user drops the draft', () async {
    final (c, b) = await _container();
    c.listen(createWizardProvider, (_, _) {});
    c.read(createWizardProvider.notifier)
      ..startScratch()
      ..update((d) => d.copyWith(title: 'Ece\'nin planı'));
    await b.auth.signIn(email: 'mert@ornek.com', password: fakeSeedPassword);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(createWizardProvider), isNull);
  });

  test('template and past-event starts land on the details step', () async {
    final (c, _) = await _container();
    final wizard = c.read(createWizardProvider.notifier);
    wizard.startFromTemplate(
      createTemplates.firstWhere((t) => t.id == 'forest-picnic'),
    );
    final draft = c.read(createWizardProvider)!;
    expect(draft.step, WizardStep.details);
    expect(draft.furthest, WizardStep.details);
    expect(draft.source, WizardSource.template);
    expect(draft.tasks, isNotEmpty);
    expect(draft.options, isNotEmpty);

    wizard.startFromPrefill(
      CreatePrefill.withFriends(const ['user-2']),
      WizardSource.friends,
      step: WizardStep.type,
    );
    expect(c.read(createWizardProvider)!.step, WizardStep.type);
    expect(c.read(createWizardProvider)!.inviteIds, ['user-2']);
  });

  test('poll options use the injected clock and the poll limits', () async {
    final (c, _) = await _container();
    final wizard = c.read(createWizardProvider.notifier)..startScratch();
    // TestBackend.now: Monday 23 Nov 2026, 10:00.
    expect(wizard.addOption(DateTime(2026, 11, 23, 9)), TimeOptionError.inPast);
    expect(wizard.addOption(DateTime(2026, 11, 23, 11)), isNull);
    expect(
      wizard.addOption(DateTime(2026, 11, 23, 11)),
      TimeOptionError.duplicate,
    );
    for (var day = 1; day < PollRules.maxOptions; day++) {
      expect(wizard.addOption(DateTime(2026, 12, day, 19)), isNull);
    }
    expect(
      wizard.addOption(DateTime(2026, 12, 20, 19)),
      TimeOptionError.tooMany,
    );
  });

  test('a mode without the poll never asks for time options', () async {
    final backend = TestBackend();
    await backend.auth.signIn(
      email: 'ece@ornek.com',
      password: fakeSeedPassword,
    );
    final c = ProviderContainer(
      overrides: [
        ...backend.overrides,
        capabilitiesProvider.overrideWithValue(eventsOnlyCapabilities),
      ],
    );
    addTearDown(c.dispose);
    final wizard = c.read(createWizardProvider.notifier)
      ..update(
        (d) => d.copyWith(
          step: WizardStep.time,
          title: 'Kahve',
          inviteIds: const ['user-2'],
        ),
      );
    expect(wizard.next(), isEmpty);
    final draft = c.read(createWizardProvider)!;
    expect(draft.pollEnabled, isFalse);
    expect(draft.inviteIds, isEmpty);
    expect(wizard.firstInvalidStep(), isNull);
  });

  test('createFromDraft: event, then tasks, options and invites', () async {
    final (_, b) = await _container();
    final draft = WizardDraft.scratch
        .copyWith(title: 'Kahve', budgetText: '150', expectedParticipants: 3)
        .addTask('Termos', TaskCategory.drinks, note: 'Büyük olan')
        .addOption(DateTime(2026, 11, 28, 10), now: TestBackend.now)
        .$1
        .addOption(DateTime(2026, 11, 29, 10), now: TestBackend.now)
        .$1
        .toggleInvite('user-2');
    final created = await createFromDraft(
      draft,
      userId: 'user-1',
      // One option passed while the wizard was open: it is skipped.
      now: DateTime(2026, 11, 28, 12),
      events: b.events,
      tasks: b.tasks,
      poll: b.poll,
      friends: b.friends,
    );
    final id = created.event.id;
    expect(created.notAdded, isEmpty);
    expect(created.event.budgetPerPerson, const Money(15000));
    final tasks = await b.tasks.watchTasks(id).first;
    expect(tasks.single.note, 'Büyük olan');
    final options = await b.poll.watchOptions(id).first;
    expect(options.map((o) => o.startsAt), [DateTime(2026, 11, 29, 10)]);
    expect(b.events.membersOf(id).last.rsvp, Rsvp.pending);
  });

  test('createFromDraft: features that are off are skipped', () async {
    final (_, b) = await _container();
    final draft = WizardDraft.scratch
        .copyWith(title: 'Sadece etkinlik')
        .addTask('Ekmek', TaskCategory.food)
        .addOption(DateTime(2026, 11, 28, 10), now: TestBackend.now)
        .$1;
    final created = await createFromDraft(
      draft,
      userId: 'user-1',
      now: TestBackend.now,
      events: b.events,
    );
    expect(await b.tasks.watchTasks(created.event.id).first, isEmpty);
    expect(await b.poll.watchOptions(created.event.id).first, isEmpty);
  });
}
