import 'package:etkinlik_organizatoru/core/widgets/gradient_button.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_wizard.dart';
import 'package:etkinlik_organizatoru/features/create/presentation/create_strings.dart';
import 'package:etkinlik_organizatoru/features/events/domain/invite_code.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_strings.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_screen.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

Finder _key(String key) => find.byKey(ValueKey(key));
Finder _button(String label) => find.widgetWithText(GradientButton, label);

Finder _inSection(Key section, Finder finder) =>
    find.descendant(of: find.byKey(section), matching: finder);

void main() {
  group('Oluşturma sihirbazı', () {
    testWidgets('shows Turkish validation errors', (tester) async {
      await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
      await openWizard(tester);
      await wizardNext(tester);

      await wizardNext(tester);
      expect(
        find.text(CreateStrings.issue(WizardIssue.titleRequired)),
        findsOneWidget,
      );

      await tester.enterText(_key('wizard-title'), 'ab');
      await tester.enterText(_key('wizard-location'), 'y' * 101);
      await tester.enterText(_key('wizard-description'), 'a' * 501);
      await wizardNext(tester);

      for (final issue in [
        WizardIssue.titleTooShort,
        WizardIssue.locationTooLong,
        WizardIssue.descriptionTooLong,
      ]) {
        expect(find.text(CreateStrings.issue(issue)), findsOneWidget);
      }
    });

    testWidgets('creating opens the new event with its invite code', (
      tester,
    ) async {
      await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
      await openWizard(tester);
      await wizardNext(tester);
      await tester.enterText(_key('wizard-title'), 'Bisiklet Turu');
      await wizardNext(tester);
      // The time is decided later.
      await tapVisible(tester, _key('wizard-poll-switch'));
      await wizardToSummary(tester);
      await wizardCreate(tester);

      expect(find.text('Bisiklet Turu'), findsOneWidget);
      expect(find.text(EventsStrings.timeBeingVoted), findsOneWidget);
      // The invite code card shows a fresh, valid code.
      final codes = find.byWidgetPredicate(
        (w) => w is Text && RegExp(r'^[A-Z2-9]{6}$').hasMatch(w.data ?? ''),
      );
      expect(codes, findsOneWidget);
      expect(InviteCode.isValid(tester.widget<Text>(codes).data!), isTrue);
    });
  });

  group('Kodla Katıl', () {
    Future<void> openJoin(WidgetTester tester, String email) async {
      await pumpTestApp(tester, signedInAs: email);
      await tapVisible(tester, find.text(HomeStrings.navEvents));
      await tapVisible(tester, find.text(EventsStrings.joinTitle));
    }

    testWidgets('unknown code shows the Turkish not-found message', (
      tester,
    ) async {
      await openJoin(tester, 'selin@ornek.com');

      await tester.enterText(find.byType(TextField), 'zzzzzz');
      expect(find.text('ZZZZZZ'), findsOneWidget);
      await tapVisible(tester, _button(EventsStrings.checkCode));

      expect(find.text(EventsStrings.codeNotFound), findsOneWidget);
      expect(_button(EventsStrings.join), findsNothing);
    });

    testWidgets('invalid characters show a format message', (tester) async {
      await openJoin(tester, 'selin@ornek.com');

      await tester.enterText(find.byType(TextField), 'ABC0EF');
      await tapVisible(tester, _button(EventsStrings.checkCode));

      expect(
        find.text(
          EventsStrings.inviteCodeError(InviteCodeError.invalidCharacters),
        ),
        findsOneWidget,
      );
    });

    testWidgets('preview, join, then answer on the detail screen', (
      tester,
    ) async {
      await openJoin(tester, 'selin@ornek.com');

      await tester.enterText(find.byType(TextField), 'fmg9q6');
      await tapVisible(tester, _button(EventsStrings.checkCode));
      expect(find.text('Film Gecesi'), findsWidgets);
      expect(
        find.text(EventsStrings.organizedBy('Berk Şahin')),
        findsOneWidget,
      );
      expect(find.text(EventsStrings.memberCount(3)), findsOneWidget);

      await tapVisible(tester, _button(EventsStrings.join));

      // Detail screen: 4 members, Selin's answer is pending.
      expect(find.text('FMG9Q6'), findsOneWidget);
      expect(find.text('${EventsStrings.members} (4)'), findsOneWidget);
      expect(find.text('2 Bekliyor'), findsOneWidget);

      await tapVisible(tester, find.text('Katılıyorum'));
      expect(find.text('1 Bekliyor'), findsOneWidget);
      expect(find.text('2 Katılıyor'), findsOneWidget);
    });
  });

  group('Ana Sayfa', () {
    testWidgets('Katıl moves an invite to Yaklaşan Etkinlikler', (
      tester,
    ) async {
      await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
      const invites = HomeScreen.invitesKey;
      const upcoming = HomeScreen.upcomingKey;

      expect(_inSection(invites, find.text('Abant Kampı')), findsOneWidget);
      expect(_inSection(upcoming, find.text('Abant Kampı')), findsNothing);

      await tapVisible(
        tester,
        _inSection(invites, find.text(HomeStrings.accept)),
      );

      expect(_inSection(invites, find.text('Abant Kampı')), findsNothing);
      expect(
        _inSection(invites, find.text(HomeStrings.noInvites)),
        findsOneWidget,
      );
      expect(_inSection(upcoming, find.text('Abant Kampı')), findsOneWidget);
    });

    testWidgets('Reddet removes the invite without adding it to upcoming', (
      tester,
    ) async {
      await pumpTestApp(tester, signedInAs: 'ece@ornek.com');

      await tapVisible(
        tester,
        _inSection(HomeScreen.invitesKey, find.text(HomeStrings.decline)),
      );

      expect(find.text('Abant Kampı'), findsNothing);
    });

    testWidgets('switching user changes the home content', (tester) async {
      await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
      expect(richTextContaining('Ece!'), findsOneWidget);
      expect(
        _inSection(HomeScreen.invitesKey, find.text('Abant Kampı')),
        findsOneWidget,
      );

      await tapVisible(tester, find.byTooltip(HomeStrings.account));
      await tapVisible(tester, find.text('Mert Kaya'));

      expect(richTextContaining('Mert!'), findsOneWidget);
      expect(
        _inSection(HomeScreen.invitesKey, find.text('Film Gecesi')),
        findsOneWidget,
      );
      expect(
        _inSection(HomeScreen.invitesKey, find.text('Abant Kampı')),
        findsNothing,
      );
      expect(
        _inSection(HomeScreen.upcomingKey, find.text('Abant Kampı')),
        findsOneWidget,
      );
    });
  });
}
