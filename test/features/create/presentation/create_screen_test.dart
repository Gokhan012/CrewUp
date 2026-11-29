import 'package:etkinlik_organizatoru/core/capabilities.dart';
import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_wizard.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_strings.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_wizard_controller.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_wizard_screen.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/event_detail_screen.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/join_event_screen.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/poll/domain/time_option.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

// TestBackend.now is Monday 23 Nov 2026, 10:00.

Future<TestBackend> _openCreate(
  WidgetTester tester, {
  TestBackend? backend,
  List<Override> overrides = const [],
}) async {
  final b = await pumpTestApp(
    tester,
    backend: backend,
    signedInAs: 'ece@ornek.com',
    overrides: overrides,
  );
  await tapVisible(tester, find.byTooltip(HomeStrings.createEvent));
  return b;
}

Finder _key(String key) => find.byKey(ValueKey(key));

WizardDraft? _draft(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
        .read(createWizardProvider);

/// The event Ece created last.
String _newEvent(TestBackend b) => b.events.memberEventIds('user-1').last;

Future<List<Task>> _tasks(
  WidgetTester tester,
  TestBackend b,
  String id,
) async => (await tester.runAsync(() => b.tasks.watchTasks(id).first))!;

Future<List<TimeOption>> _options(
  WidgetTester tester,
  TestBackend b,
  String id,
) async => (await tester.runAsync(() => b.poll.watchOptions(id).first))!;

Future<void> _typeTitle(WidgetTester tester, String title) async {
  await tester.enterText(_key('wizard-title'), title);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the hub: plan, join, friends, templates, past events, tips', (
    tester,
  ) async {
    await _openCreate(tester);
    for (final key in ['create-plan', 'create-join', 'create-friends']) {
      expect(_key(key), findsOneWidget, reason: key);
    }
    // No draft yet.
    expect(_key('create-draft'), findsNothing);
    expect(_key('template-forest-picnic'), findsOneWidget);
    await tester.ensureVisible(_key('tips'));
    await tester.pumpAndSettle();
    expect(_key('past-event-5'), findsOneWidget);

    // Tips change only on tap.
    final tip = find.descendant(of: _key('tips'), matching: find.byType(Text));
    final before = tester.widget<Text>(tip.first).data;
    await tapVisible(tester, find.text(CreateStrings.nextTip));
    expect(tester.widget<Text>(tip.first).data, isNot(before));
  });

  testWidgets('template search and category filter', (tester) async {
    await _openCreate(tester);
    await tester.enterText(find.byType(TextField), 'kamp');
    await tester.pumpAndSettle();
    expect(_key('template-weekend-camp'), findsOneWidget);
    expect(_key('template-movie-night'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text(CreateStrings.noTemplates), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tapVisible(tester, _key('template-filter-movieNight'));
    expect(_key('template-movie-night'), findsOneWidget);
    expect(_key('template-series-marathon'), findsOneWidget);
    expect(_key('template-forest-picnic'), findsNothing);
  });

  testWidgets('from scratch: every step validates, back keeps the data', (
    tester,
  ) async {
    final b = await _openCreate(tester);
    await tapVisible(tester, _key('create-plan'));
    expect(find.byType(CreateWizardScreen), findsOneWidget);

    // Step 1: a category, no template.
    await tapVisible(tester, _key('wizard-category-movieNight'));
    await wizardNext(tester);

    // Step 2: the title is required.
    await wizardNext(tester);
    expect(
      find.text(CreateStrings.issue(WizardIssue.titleRequired)),
      findsWidgets,
    );
    await _typeTitle(tester, 'Pi');
    await wizardNext(tester);
    expect(
      find.text(CreateStrings.issue(WizardIssue.titleTooShort)),
      findsWidgets,
    );
    await _typeTitle(tester, 'Cuma film gecesi');
    // The live preview follows the title.
    expect(
      find.descendant(
        of: _key('wizard-preview'),
        matching: find.text('Cuma film gecesi'),
      ),
      findsOneWidget,
    );
    await tapVisible(tester, _key('wizard-place-Ev'));
    await wizardNext(tester);

    // Step 3: an option is needed while the poll is on.
    await wizardNext(tester);
    expect(
      find.text(CreateStrings.issue(WizardIssue.noTimeOptions)),
      findsWidgets,
    );
    final friday = DateTime(2026, 11, 27, 20);
    await tapVisible(tester, _key('wizard-quick-${friday.toIso8601String()}'));
    expect(_key('wizard-option-${friday.toIso8601String()}'), findsOneWidget);

    // Back to the details and forward again: nothing is lost.
    await tapVisible(tester, _key('wizard-back'));
    expect(find.text('Cuma film gecesi'), findsWidgets);
    await wizardNext(tester);
    expect(_key('wizard-option-${friday.toIso8601String()}'), findsOneWidget);
    await wizardNext(tester);

    // Step 4: 3 people expected.
    await tapVisible(tester, _key('wizard-fewer'));
    expect(find.text(CreateStrings.people(3)), findsWidgets);
    await wizardNext(tester);

    // Step 5: a task and a budget (invalid first).
    await tapVisible(tester, _key('wizard-add-task'));
    await tester.enterText(_key('wizard-task-title'), 'Mısır');
    await tapVisible(tester, find.text(CreateStrings.save));
    await tester.enterText(_key('wizard-budget'), '12,345');
    await tester.pumpAndSettle();
    await wizardNext(tester);
    expect(
      find.text(CreateStrings.issue(WizardIssue.budgetInvalid)),
      findsWidgets,
    );
    await tapVisible(tester, _key('wizard-budget-25000'));
    expect(
      find.text(CreateStrings.estimate('₺750', '₺250', 3)),
      findsOneWidget,
    );
    await wizardNext(tester);

    // Step 6: the summary, then create.
    expect(_key('wizard-step-summary'), findsOneWidget);
    expect(_key('wizard-summary-budget'), findsOneWidget);
    await wizardCreate(tester);

    expect(find.byType(EventDetailScreen), findsOneWidget);
    final id = _newEvent(b);
    final event = b.events.findEvent(id)!;
    expect(event.title, 'Cuma film gecesi');
    expect(event.location, 'Ev');
    expect(event.budgetPerPerson, const Money(25000));
    expect((await _tasks(tester, b, id)).map((t) => t.title), ['Mısır']);
    expect((await _options(tester, b, id)).map((o) => o.startsAt), [friday]);
    // The draft is gone.
    expect(_draft(tester), isNull);
  });

  testWidgets('a template starts on the details step, all prefilled', (
    tester,
  ) async {
    final b = await _openCreate(tester);
    await tapVisible(tester, _key('template-filter-movieNight'));
    await tapVisible(tester, _key('template-movie-night'));

    expect(_draft(tester)!.step, WizardStep.details);
    expect(find.widgetWithText(TextField, 'Film gecesi'), findsOneWidget);
    await wizardNext(tester);
    // Suggested times resolved with the clock.
    expect(
      _key('wizard-option-${DateTime(2026, 11, 27, 21).toIso8601String()}'),
      findsOneWidget,
    );
    await wizardToSummary(tester);
    await wizardCreate(tester);

    final id = _newEvent(b);
    expect((await _tasks(tester, b, id)).map((t) => t.title), [
      'Patlamış mısır',
      'İçecekler',
      'Projeksiyon veya ekran',
      'Film listesi',
    ]);
    expect((await _options(tester, b, id)).map((o) => o.startsAt), [
      DateTime(2026, 11, 27, 21),
      DateTime(2026, 11, 28, 21),
      DateTime(2026, 12, 4, 21),
    ]);
    expect(find.textContaining(CreateStrings.extrasFailed), findsNothing);
  });

  testWidgets('suggested times that have passed are left out', (tester) async {
    // The app's clock: Wednesday 25 Nov, 20:00 ("Bu çarşamba 19:00" passed).
    final b = await _openCreate(
      tester,
      backend: TestBackend(uiClockOffset: const Duration(days: 2, hours: 10)),
    );
    await tester.enterText(find.byType(TextField), 'kitap');
    await tester.pumpAndSettle();
    await tapVisible(tester, _key('template-book-club'));
    await wizardToSummary(tester);
    await wizardCreate(tester);

    final options = await _options(tester, b, _newEvent(b));
    expect(options.map((o) => o.startsAt), [
      DateTime(2026, 11, 26, 19),
      DateTime(2026, 12, 2, 19),
    ]);
  });

  testWidgets('from a past event: details and tasks only', (tester) async {
    final b = await _openCreate(tester);
    final source = await _tasks(tester, b, 'event-5');
    await tapVisible(tester, _key('past-event-5'));

    expect(_draft(tester)!.step, WizardStep.details);
    expect(find.widgetWithText(TextField, 'Ev Partisi (yeni)'), findsOneWidget);
    await wizardNext(tester);
    // No times are copied: decide later.
    await tapVisible(tester, _key('wizard-poll-switch'));
    await wizardToSummary(tester);
    await wizardCreate(tester);

    final id = _newEvent(b);
    expect(id, isNot('event-5'));
    final event = b.events.findEvent(id)!;
    expect(event.chosenTime, isNull);
    expect(event.finishedAt, isNull);
    expect(b.events.membersOf(id).map((m) => m.userId), ['user-1']);
    final copied = await _tasks(tester, b, id);
    expect(copied.map((t) => t.title), source.map((t) => t.title));
    expect(copied.every((t) => t.assigneeId == null && !t.done), isTrue);
    expect(await _options(tester, b, id), isEmpty);
  });

  testWidgets('with friends: picked on the hub and in step 4', (tester) async {
    final b = await _openCreate(tester);
    await tapVisible(tester, _key('create-friends'));
    await tapVisible(tester, _key('pick-friend-user-2'));
    await tapVisible(tester, find.text(CreateStrings.continueWith(1)));
    expect(_draft(tester)!.step, WizardStep.type);
    await wizardNext(tester);
    await _typeTitle(tester, 'Kahve buluşması');
    await wizardNext(tester);
    await tapVisible(tester, _key('wizard-poll-switch'));
    await wizardNext(tester);

    // Step 4: Mert is chosen; search and add Selin.
    expect(find.text(CreateStrings.chosenCount(1)), findsOneWidget);
    await tester.enterText(_key('wizard-friend-search'), 'sel');
    await tester.pumpAndSettle();
    expect(_key('wizard-friend-user-2'), findsNothing);
    await tapVisible(tester, _key('wizard-friend-user-3'));
    expect(find.text(CreateStrings.chosenCount(2)), findsOneWidget);
    await wizardToSummary(tester);
    expect(find.text('Selin Aydın'), findsOneWidget);
    await wizardCreate(tester);

    final members = b.events.membersOf(_newEvent(b));
    expect(members.map((m) => m.userId), ['user-1', 'user-2', 'user-3']);
    expect(members.skip(1).every((m) => m.rsvp == Rsvp.pending), isTrue);
  });

  testWidgets('closing asks first; the draft can be resumed or discarded', (
    tester,
  ) async {
    await _openCreate(tester);
    // Nothing entered: closes without asking, no draft.
    await tapVisible(tester, _key('create-plan'));
    await tapVisible(tester, _key('wizard-close'));
    expect(find.byType(CreateWizardScreen), findsNothing);
    expect(_key('create-draft'), findsNothing);

    await tapVisible(tester, _key('create-plan'));
    await wizardNext(tester);
    await _typeTitle(tester, 'Yarım kalan plan');
    await tapVisible(tester, _key('wizard-close'));
    expect(find.text(CreateStrings.closeTitle), findsOneWidget);
    // "Devam et" stays in the wizard.
    await tapVisible(tester, find.text(CreateStrings.closeStay));
    expect(find.byType(CreateWizardScreen), findsOneWidget);
    await tapVisible(tester, _key('wizard-close'));
    await tapVisible(tester, find.text(CreateStrings.closeKeep));

    expect(find.byType(CreateWizardScreen), findsNothing);
    expect(_key('create-draft'), findsOneWidget);
    expect(find.text('Yarım kalan plan'), findsOneWidget);
    expect(
      find.text(CreateStrings.draftStep(WizardStep.details)),
      findsOneWidget,
    );

    // Resume: same step, same title.
    await tapVisible(tester, _key('draft-resume'));
    expect(find.widgetWithText(TextField, 'Yarım kalan plan'), findsOneWidget);
    // The system back on step 2 goes to step 1, not out.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_draft(tester)!.step, WizardStep.type);
    await tapVisible(tester, _key('wizard-close'));
    await tapVisible(tester, find.text(CreateStrings.closeKeep));

    // Starting a new plan asks before replacing the draft.
    await tapVisible(tester, _key('create-plan'));
    expect(find.text(CreateStrings.replaceTitle), findsOneWidget);
    await tapVisible(tester, find.text(CreateStrings.keep));
    expect(find.byType(CreateWizardScreen), findsNothing);

    await tapVisible(tester, _key('draft-discard'));
    await tapVisible(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(CreateStrings.discard),
      ),
    );
    expect(_key('create-draft'), findsNothing);
    expect(_draft(tester), isNull);
  });

  testWidgets('summary "Düzenle" jumps to the step and back', (tester) async {
    await _openCreate(tester);
    await tapVisible(tester, _key('template-movie-night'));
    await wizardToSummary(tester);
    await tapVisible(tester, _key('wizard-edit-details'));
    expect(_draft(tester)!.step, WizardStep.details);
    await _typeTitle(tester, 'Pazar filmi');
    // Reached steps can be jumped to from the progress bar.
    await tapVisible(tester, _key('wizard-progress-summary'));
    expect(find.text('Pazar filmi'), findsWidgets);
  });

  testWidgets('a failing extra keeps the event and says what failed', (
    tester,
  ) async {
    final b = await _openCreate(tester);
    await tapVisible(tester, _key('create-friends'));
    await tapVisible(tester, _key('pick-friend-user-2'));
    await tapVisible(tester, find.text(CreateStrings.continueWith(1)));
    // Mert unfriends Ece before she creates: the invite fails.
    b.social.update((g) => g.unfriend('user-2', 'user-1'));
    await wizardNext(tester);
    await _typeTitle(tester, 'Kahve buluşması');
    await wizardNext(tester);
    await tapVisible(tester, _key('wizard-poll-switch'));
    await wizardToSummary(tester);
    await wizardCreate(tester);

    expect(find.byType(EventDetailScreen), findsOneWidget);
    expect(
      find.text('${CreateStrings.extrasFailed}${CreateStrings.failedInvites}.'),
      findsOneWidget,
    );
    expect(b.events.membersOf(_newEvent(b)).map((m) => m.userId), ['user-1']);
  });

  testWidgets('success: a checkmark, then the new event', (tester) async {
    await _openCreate(tester);
    await tapVisible(tester, _key('template-movie-night'));
    await wizardToSummary(tester);
    await tester.tap(_key('wizard-next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_key('wizard-success'), findsOneWidget);
    expect(find.text(CreateStrings.created), findsOneWidget);
    // A second tap while it runs does nothing (no second event).
    await tester.tap(_key('wizard-next'), warnIfMissed: false);
    await tester.pump(CreateWizardScreen.successDuration);
    await tester.pumpAndSettle();
    expect(find.byType(EventDetailScreen), findsOneWidget);
    expect(find.byType(CreateWizardScreen), findsNothing);
  });

  testWidgets('success without animations: straight to the event', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final b = await _openCreate(tester);
    final before = b.events.memberEventIds('user-1').length;
    await tapVisible(tester, _key('template-movie-night'));
    await wizardToSummary(tester);
    await tester.tap(_key('wizard-next'));
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(EventDetailScreen), findsOneWidget);
    expect(b.events.memberEventIds('user-1'), hasLength(before + 1));
  });

  testWidgets('join opens the join screen', (tester) async {
    await _openCreate(tester);
    await tapVisible(tester, _key('create-join'));
    expect(find.byType(JoinEventScreen), findsOneWidget);
  });

  testWidgets('Supabase mode: no friends anywhere; tasks and poll options '
      'are created through the repositories', (tester) async {
    final b = await _openCreate(
      tester,
      overrides: [
        capabilitiesProvider.overrideWithValue(Capabilities.supabase7b),
      ],
    );
    expect(_key('create-friends'), findsNothing);

    await tapVisible(tester, _key('template-filter-movieNight'));
    await tapVisible(tester, _key('template-movie-night'));
    await wizardNext(tester); // details → time
    await wizardNext(tester); // time → people
    expect(_draft(tester)!.step, WizardStep.people);
    expect(find.text(CreateStrings.friendsTitle), findsNothing);
    expect(_key('wizard-friend-search'), findsNothing);
    expect(find.text(CreateStrings.inviteCodeTitle), findsOneWidget);
    await wizardToSummary(tester);
    await wizardCreate(tester);

    final id = _newEvent(b);
    expect(await _tasks(tester, b, id), hasLength(4));
    expect(await _options(tester, b, id), hasLength(3));
  });
}
