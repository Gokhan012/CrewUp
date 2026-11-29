import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/core/capabilities.dart';
import 'package:etkinlik_organizatoru/features/album/presentation/album_strings.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_strings.dart';
import 'package:etkinlik_organizatoru/features/expenses/presentation/expenses_strings.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/poll/presentation/poll_strings.dart';
import 'package:etkinlik_organizatoru/features/tasks/presentation/tasks_strings.dart';
import 'package:etkinlik_organizatoru/features/memory_stories/presentation/memory_stories_strings.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

// The flags are applied on top of the fake backend: no Supabase is used.
void main() {
  final cards = [
    PollStrings.title,
    TasksStrings.title,
    ExpensesStrings.title,
    AlbumStrings.album,
  ];

  testWidgets('fake mode: every card on the event detail', (tester) async {
    await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    await pushRoute(tester, AppRoutes.event('event-5')); // finished
    for (final title in cards) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text(MemoryStoriesStrings.watch), findsOneWidget);
  });

  testWidgets('Supabase-mode flags hide the unfinished cards', (tester) async {
    await pumpTestApp(
      tester,
      signedInAs: 'mert@ornek.com',
      overrides: [
        capabilitiesProvider.overrideWithValue(eventsOnlyCapabilities),
      ],
    );
    // Home: no bell, no Anılar, no memory stories card; search stays.
    expect(find.byTooltip(HomeStrings.notifications), findsNothing);
    expect(find.byTooltip(HomeStrings.search), findsOneWidget);
    expect(find.text(AlbumStrings.memories), findsNothing);
    expect(find.text(MemoryStoriesStrings.readyHeadline), findsNothing);

    await pushRoute(tester, AppRoutes.event('event-5'));
    for (final title in cards) {
      expect(find.text(title), findsNothing, reason: title);
    }
    expect(find.text(MemoryStoriesStrings.watch), findsNothing);
    expect(find.text(EventsStrings.seeSummary), findsNothing);
    // The events part is still there.
    expect(find.text(EventsStrings.inviteCode), findsOneWidget);
    expect(find.text(EventsStrings.myRsvp), findsOneWidget);

    await tapVisible(tester, find.byTooltip(EventsStrings.menu));
    expect(find.text(EventsStrings.summary), findsNothing);
    expect(find.text(EventsStrings.edit), findsOneWidget);
  });

  testWidgets('Supabase-mode flags (7a): no poll or tasks in the wizard, '
      'budget stays', (tester) async {
    await pumpTestApp(
      tester,
      signedInAs: 'ece@ornek.com',
      overrides: [
        capabilitiesProvider.overrideWithValue(eventsOnlyCapabilities),
      ],
    );
    await openWizard(tester);
    await wizardNext(tester);
    await tester.enterText(find.byKey(const ValueKey('wizard-title')), 'Kahve');
    await wizardNext(tester);
    expect(find.text(CreateStrings.pollUnavailable), findsOneWidget);
    await wizardNext(tester);
    await wizardNext(tester);
    expect(find.byKey(const ValueKey('wizard-add-task')), findsNothing);
    expect(find.byKey(const ValueKey('wizard-budget')), findsOneWidget);
  });
}
