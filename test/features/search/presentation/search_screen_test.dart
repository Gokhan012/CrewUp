import 'package:etkinlik_organizatoru/features/events/presentation/events_strings.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/join_event_screen.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/widgets/event_widgets.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/search/presentation/search_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

Finder _result(String eventId) => find.byKey(ValueKey('result-$eventId'));

Future<void> _openSearch(WidgetTester tester, String email) async {
  await pumpTestApp(tester, signedInAs: email);
  await tapVisible(tester, find.byTooltip(HomeStrings.search));
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  // Debounce is zero in tests; the code lookup has fake latency.
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('"belgrad" finds Belgrad Ormanı Pikniği and highlights it', (
    tester,
  ) async {
    await _openSearch(tester, 'ece@ornek.com');
    expect(find.text(SearchStrings.categories), findsOneWidget);

    await _type(tester, 'belgrad');
    expect(_result('event-1'), findsOneWidget);
    expect(_result('event-2'), findsNothing);
    final card = tester.widget<EventCard>(_result('event-1'));
    expect(card.titleHighlight, (0, 7));

    // Turkish capital İ: "İÇECEK" is not in a title; "SELİN" matches
    // "Selin'in Doğum Günü".
    await _type(tester, 'SELİN');
    expect(_result('event-3'), findsOneWidget);
    // By location.
    await _type(tester, 'moda');
    expect(_result('event-3'), findsOneWidget);
    expect(tester.widget<EventCard>(_result('event-3')).titleHighlight, isNull);
  });

  testWidgets('an invite code of an event I am not in shows "Katıl"', (
    tester,
  ) async {
    // Selin is not in Film Gecesi (FMG9Q6).
    await _openSearch(tester, 'selin@ornek.com');
    await _type(tester, 'fmg9q6');

    expect(find.byKey(const Key('code-card')), findsOneWidget);
    expect(find.text(SearchStrings.codeFound), findsOneWidget);
    expect(find.text('Film Gecesi'), findsWidgets); // title and category
    await tapVisible(tester, find.text(SearchStrings.join));
    expect(find.byType(JoinEventScreen), findsOneWidget);
    expect(find.text('FMG9Q6'), findsOneWidget);
    expect(find.text(EventsStrings.join), findsOneWidget);
  });

  testWidgets('a code of my own event says it is in my list', (tester) async {
    await _openSearch(tester, 'ece@ornek.com');
    await _type(tester, 'PKN4X7');
    expect(find.text(SearchStrings.codeMine), findsOneWidget);
    expect(find.text(SearchStrings.open), findsOneWidget);
  });

  testWidgets('the filter sheet narrows the results', (tester) async {
    await _openSearch(tester, 'ece@ornek.com');
    await tapVisible(tester, find.byTooltip(SearchStrings.filters));
    await tapVisible(tester, find.byKey(const ValueKey('role-owned')));
    await tapVisible(tester, find.text(SearchStrings.apply));

    // Ece owns only Belgrad Ormanı Pikniği.
    expect(_result('event-1'), findsOneWidget);
    expect(_result('event-3'), findsNothing);

    await tapVisible(tester, find.byTooltip(SearchStrings.filters));
    await tapVisible(tester, find.text(SearchStrings.clear));
    await tapVisible(tester, find.byKey(const ValueKey('status-finished')));
    await tapVisible(tester, find.text(SearchStrings.apply));
    expect(_result('event-5'), findsOneWidget);
    expect(_result('event-1'), findsNothing);
  });

  testWidgets('a recent search appears after opening a result and can go', (
    tester,
  ) async {
    await _openSearch(tester, 'ece@ornek.com');
    await _type(tester, 'kamp');
    await tapVisible(tester, _result('event-2'));
    await tapVisible(tester, find.byType(BackButton));

    await tapVisible(tester, find.byTooltip(SearchStrings.clearQuery));
    expect(find.text(SearchStrings.recents), findsOneWidget);
    expect(find.byKey(const ValueKey('recent-kamp')), findsOneWidget);

    await tapVisible(tester, find.byTooltip(SearchStrings.removeRecent));
    expect(find.byKey(const ValueKey('recent-kamp')), findsNothing);
    expect(find.text(SearchStrings.recents), findsNothing);
  });

  testWidgets('no results offers "Kodla Katıl"', (tester) async {
    await _openSearch(tester, 'ece@ornek.com');
    await _type(tester, 'xyzxyz');
    expect(find.text(SearchStrings.noResults), findsOneWidget);
    expect(find.text(EventsStrings.joinTitle), findsOneWidget);
  });
}
