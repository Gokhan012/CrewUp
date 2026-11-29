import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/core/formatters.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_strings.dart';
import 'package:etkinlik_organizatoru/features/poll/presentation/poll_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

/// Seeded "Abant Kampı" poll (owner Mert), relative to TestBackend.now:
/// option-2-1 (+12 days 10:00): Mert, Selin; option-2-2 (+19 days): Mert,
/// Berk; option-2-3 (+26 days): Selin. 1 and 2 tie, 1 is earlier.
const _camp = 'event-2';

Finder _card(String optionId) => find.byKey(ValueKey(optionId));
Finder _inCard(String optionId, Finder finder) =>
    find.descendant(of: _card(optionId), matching: finder);

/// Option card ids from top to bottom.
List<String> _optionOrder(WidgetTester tester) {
  final cards = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('option-'),
  );
  final items = [
    for (final e in cards.evaluate())
      (
        (e.widget.key! as ValueKey<String>).value,
        tester.getTopLeft(find.byWidget(e.widget)).dy,
      ),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final i in items) i.$1];
}

void main() {
  testWidgets('my vote updates the count and the "Önde" badge', (tester) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await pushRoute(tester, AppRoutes.eventPoll(_camp));

    expect(
      _inCard('option-2-1', find.text(PollStrings.leader)),
      findsOneWidget,
    );
    expect(_inCard('option-2-2', find.text(PollStrings.leader)), findsNothing);
    expect(_inCard('option-2-2', find.text('2 oy')), findsOneWidget);

    await tapVisible(
      tester,
      _inCard('option-2-2', find.byTooltip(PollStrings.myVote)),
    );

    expect(_inCard('option-2-2', find.text('3 oy')), findsOneWidget);
    expect(_optionOrder(tester), ['option-2-1', 'option-2-2', 'option-2-3']);
    expect(
      _inCard('option-2-2', find.text(PollStrings.leader)),
      findsOneWidget,
    );
    expect(_inCard('option-2-1', find.text(PollStrings.leader)), findsNothing);

    // Tapping again removes the vote; the tie goes back to the earlier one.
    await tapVisible(
      tester,
      _inCard('option-2-2', find.byTooltip(PollStrings.removeMyVote)),
    );
    expect(_inCard('option-2-2', find.text('2 oy')), findsOneWidget);
    expect(
      _inCard('option-2-1', find.text(PollStrings.leader)),
      findsOneWidget,
    );
  });

  testWidgets('owner chooses a time and the detail header shows it', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    await pushRoute(tester, AppRoutes.event(_camp));
    expect(find.text(EventsStrings.timeBeingVoted), findsOneWidget);

    await tapVisible(tester, find.text(PollStrings.vote));
    await tapVisible(
      tester,
      _inCard('option-2-2', find.text(PollStrings.choose)),
    );
    final chosen = TestBackend.now.add(const Duration(days: 19));
    final label = formatEventTime(chosen);
    expect(find.text(PollStrings.chooseBody(label)), findsOneWidget);
    await tapVisible(tester, find.text(PollStrings.confirmChoose));

    expect(
      _inCard('option-2-2', find.text(PollStrings.chosenBadge)),
      findsOneWidget,
    );
    // The chosen option moves to the top; the rest stay chronological.
    expect(_optionOrder(tester), ['option-2-2', 'option-2-1', 'option-2-3']);
    expect(find.text(PollStrings.addOption), findsNothing);
    expect(find.text(PollStrings.clearChoice), findsOneWidget);

    await tapVisible(tester, find.byType(BackButton));
    expect(find.text(EventsStrings.timeBeingVoted), findsNothing);
    // Header and poll card both show the chosen time.
    expect(find.text(label), findsNWidgets(2));
  });

  testWidgets('a member sees no owner controls', (tester) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await pushRoute(tester, AppRoutes.eventPoll(_camp));

    expect(find.byTooltip(PollStrings.myVote), findsWidgets);
    expect(find.text(PollStrings.addOption), findsNothing);
    expect(find.text(PollStrings.choose), findsNothing);
    expect(find.byTooltip(PollStrings.deleteOption), findsNothing);
    expect(find.text(PollStrings.memberHint), findsOneWidget);
  });

  testWidgets('a member sees a closed poll read-only', (tester) async {
    // "Belgrad Ormanı Pikniği": owner Ece, Mert is a member; time chosen.
    await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    await pushRoute(tester, AppRoutes.eventPoll('event-1'));

    expect(
      _inCard('option-1-1', find.text(PollStrings.chosenBadge)),
      findsOneWidget,
    );
    expect(find.text(PollStrings.clearChoice), findsNothing);
    expect(find.byTooltip(PollStrings.myVote), findsNothing);
    expect(find.byTooltip(PollStrings.removeMyVote), findsNothing);
  });
}
