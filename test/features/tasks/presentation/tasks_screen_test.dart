import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_strings.dart';
import 'package:etkinlik_organizatoru/core/widgets/gradient_button.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task_templates.dart';
import 'package:etkinlik_organizatoru/features/tasks/presentation/tasks_strings.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_template.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

// Seeded "Belgrad Ormanı Pikniği" (event-1, owner Ece): task-1-1 "Mangal
// kömürü" (Ece), task-1-2 "Köfte ve tavuk" (open), task-1-7 "Mangal
// Kömürü" (Mert).
const _picnic = 'event-1';

Finder _row(String taskId) => find.byKey(ValueKey(taskId));
Finder _inRow(String taskId, Finder finder) =>
    find.descendant(of: _row(taskId), matching: finder);

Finder _duplicateWarning(List<String> names) =>
    find.text(TasksStrings.duplicate('Mangal kömürü', names));

void main() {
  testWidgets('claiming shows my name and leaves "Boşta"', (tester) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await pushRoute(tester, AppRoutes.eventTasks(_picnic));

    await tapVisible(tester, find.text(TasksStrings.filterOpen));
    expect(_row('task-1-2'), findsOneWidget);
    expect(_row('task-1-1'), findsNothing);

    await tapVisible(tester, _inRow('task-1-2', find.text(TasksStrings.claim)));
    expect(_row('task-1-2'), findsNothing);

    await tapVisible(tester, find.text(TasksStrings.filterMine));
    expect(_inRow('task-1-2', find.text('Ece')), findsOneWidget);
    expect(_inRow('task-1-2', find.text(TasksStrings.release)), findsOneWidget);
  });

  testWidgets('marking done strikes the title through', (tester) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await pushRoute(tester, AppRoutes.eventTasks(_picnic));

    TextDecoration? decoration() => tester
        .widget<Text>(_inRow('task-1-1', find.text('Mangal kömürü')))
        .style
        ?.decoration;
    expect(decoration(), isNot(TextDecoration.lineThrough));

    await tapVisible(tester, _inRow('task-1-1', find.byType(Checkbox)));
    expect(decoration(), TextDecoration.lineThrough);
    // A done task can't be released.
    expect(_inRow('task-1-1', find.text(TasksStrings.release)), findsNothing);
  });

  testWidgets('duplicate warning follows claims and releases', (tester) async {
    await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    await pushRoute(tester, AppRoutes.eventTasks(_picnic));
    expect(_duplicateWarning(['Ece', 'Mert']), findsOneWidget);

    await tapVisible(
      tester,
      _inRow('task-1-7', find.text(TasksStrings.release)),
    );
    expect(_duplicateWarning(['Ece', 'Mert']), findsNothing);

    await tapVisible(tester, _inRow('task-1-7', find.text(TasksStrings.claim)));
    expect(_duplicateWarning(['Ece', 'Mert']), findsOneWidget);

    await tapVisible(
      tester,
      _inRow('task-1-7', find.text(TasksStrings.release)),
    );
    expect(_duplicateWarning(['Ece', 'Mert']), findsNothing);
    // The food category is still unclaimed.
    expect(
      find.text(TasksStrings.unclaimed(TaskCategory.food)),
      findsOneWidget,
    );
  });

  testWidgets('owner adds from template; existing items are skipped', (
    tester,
  ) async {
    // "Film Gecesi" (event-4, owner Berk) has no tasks yet.
    final backend = await pumpTestApp(tester, signedInAs: 'berk@ornek.com');
    await pushRoute(tester, AppRoutes.eventTasks('event-4'));
    expect(find.text(TasksStrings.addTemplateTasks), findsOneWidget);

    // Add one template item by hand, written differently.
    await tapVisible(tester, find.text(TasksStrings.addTask));
    await tester.enterText(
      find.widgetWithText(TextFormField, TasksStrings.titleHint),
      'patlamış  MISIR!',
    );
    await tapVisible(
      tester,
      find.widgetWithText(GradientButton, TasksStrings.add),
    );

    final template = templateFor(EventCategory.movieNight)!;
    await tapVisible(tester, find.text(TasksStrings.fromTemplate));
    expect(find.text(TasksStrings.alreadyExists), findsOneWidget);
    await tapVisible(
      tester,
      find.text(TasksStrings.addCount(template.tasks.length - 1)),
    );

    expect(
      find.text(TasksStrings.added(template.tasks.length - 1)),
      findsOneWidget,
    );
    expect(find.text('Patlamış mısır'), findsNothing);
    expect(find.text('patlamış  MISIR!'), findsOneWidget);
    final tasks = backend.tasks;
    expect(
      (await tester.runAsync(() => tasks.watchTasks('event-4').first))!,
      hasLength(template.tasks.length),
    );
  });

  testWidgets('a member who answered "no" can\'t claim or add', (tester) async {
    // "Selin'in Doğum Günü" (event-3): Mert said no and created one task.
    await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    await pushRoute(tester, AppRoutes.eventTasks('event-3'));

    expect(find.text('Pasta'), findsOneWidget);
    expect(find.text(TasksStrings.claim), findsNothing);
    expect(find.text(TasksStrings.addTask), findsNothing);
    expect(find.text(TasksStrings.fromTemplate), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    // Only his own task ("Fotoğraf makinesi") has the menu.
    expect(find.byTooltip(TasksStrings.menu), findsOneWidget);
    expect(
      _inRow('task-3-5', find.byTooltip(TasksStrings.menu)),
      findsOneWidget,
    );
  });

  testWidgets('creating from a template adds its tasks and the budget line', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await openWizard(tester);
    // Step 1: the forest picnic template fills tasks and budget.
    final template = createTemplates.firstWhere((t) => t.id == 'forest-picnic');
    await tapVisible(
      tester,
      find.byKey(const ValueKey('wizard-template-forest-picnic')),
    );
    await wizardNext(tester);
    await tester.enterText(
      find.byKey(const ValueKey('wizard-title')),
      'Bahar Pikniği',
    );
    await wizardToSummary(tester);
    await wizardCreate(tester);

    final count = template.tasks.length;
    expect(find.text(TasksStrings.summary(0, count, 0)), findsOneWidget);
    final budget = template.budgetPerPerson;
    expect(find.text(EventsStrings.budgetLine(budget, budget)), findsOneWidget);
  });
}
