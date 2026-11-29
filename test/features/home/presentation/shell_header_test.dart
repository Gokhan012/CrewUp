import 'package:etkinlik_organizatoru/app/theme/app_spacing.dart';
import 'package:etkinlik_organizatoru/core/capabilities.dart';
import 'package:etkinlik_organizatoru/core/widgets/app_header.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/widgets/event_widgets.dart';
import 'package:etkinlik_organizatoru/features/friends/presentation/friends_providers.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_screen.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_shell.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/notifications/presentation/notifications_providers.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

// Step 8e: the home header and the bottom navigation, at the three layout
// configurations, with and without badges.

Finder _key(String key) => find.byKey(ValueKey(key));

final _badges = [
  unreadNotificationCountProvider.overrideWith((ref) => Stream.value(12)),
  friendsBadgeProvider.overrideWithValue(15),
];

void main() {
  // Real fonts: label and title widths are checked as on a device.
  setUpAll(loadAppFonts);

  for (final config in layoutConfigs) {
    group(config.name, () {
      Future<TestBackend> pump(
        WidgetTester tester, {
        String? user = 'mert@ornek.com',
        bool badges = true,
        TestBackend? backend,
        List<dynamic> overrides = const [],
      }) => pumpTestApp(
        tester,
        backend: backend,
        signedInAs: user,
        size: config.size,
        textScale: config.textScale,
        overrides: [if (badges) ..._badges, ...overrides.cast()],
      );

      testWidgets('header: symmetric padding, 48 dp targets, badge "9+"', (
        tester,
      ) async {
        await pump(tester);
        expect(tester.takeException(), isNull);
        final width = config.size.width;

        final logoLeft = tester.getTopLeft(find.byKey(HomeScreen.logoKey)).dx;
        final avatarRight = tester
            .getTopRight(find.byKey(HomeScreen.avatarKey))
            .dx;
        expect(logoLeft, closeTo(width - avatarRight, 0.5));
        expect(logoLeft, greaterThanOrEqualTo(20));

        for (final key in [
          'header-search',
          'header-notifications',
          'header-account',
        ]) {
          expect(
            tester.getSize(_key(key)),
            const Size.square(HeaderAction.target),
            reason: key,
          );
        }
        // Visual 8 dp gaps: targets are adjacent.
        expect(
          tester.getTopRight(_key('header-search')).dx,
          closeTo(tester.getTopLeft(_key('header-notifications')).dx, 0.5),
        );

        // The badge is capped and lies inside its action's bounds.
        final badge = find.descendant(
          of: _key('header-notifications'),
          matching: find.text('9+'),
        );
        expect(badge, findsOneWidget);
        final bounds = tester.getRect(_key('header-notifications'));
        final badgeRect = tester.getRect(
          find.byKey(
            const ValueKey('header-badge-${HomeStrings.notifications}'),
          ),
        );
        expect(bounds.intersect(badgeRect), badgeRect);

        // The app name stays on one line.
        final title = tester.widget<Text>(
          find.descendant(
            of: find.byKey(HomeScreen.logoKey),
            matching: find.byType(Text),
          ),
        );
        expect(title.maxLines, 1);
      });

      testWidgets('header: no badge without unread, long names fit', (
        tester,
      ) async {
        final backend = TestBackend();
        await tester.runAsync(
          () => backend.auth.signUp(
            fullName: 'Ayşegül Karaosmanoğlu Büyükşahinoğulları',
            email: 'uzun@ornek.com',
            password: 'gizli-sifre-123',
          ),
        );
        await pump(tester, user: null, badges: false, backend: backend);
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(
            const ValueKey('header-badge-${HomeStrings.notifications}'),
          ),
          findsNothing,
        );
        expect(find.text('AB'), findsOneWidget);
      });

      testWidgets('header respects horizontal safe-area insets', (
        tester,
      ) async {
        tester.view.padding = const FakeViewPadding(
          left: 24 * 3,
          right: 24 * 3,
        );
        addTearDown(tester.view.resetPadding);
        await pump(tester);
        final logoLeft = tester.getTopLeft(find.byKey(HomeScreen.logoKey)).dx;
        final avatarRight = tester
            .getTopRight(find.byKey(HomeScreen.avatarKey))
            .dx;
        expect(logoLeft, closeTo(24 + 20, 0.5));
        expect(config.size.width - avatarRight, closeTo(24 + 20, 0.5));
      });

      testWidgets('nav: five equal slots, one-line labels, selected state, '
          'badge "9+", "Oluştur" in line', (tester) async {
        await pump(tester);
        expect(tester.takeException(), isNull);
        final tabs = [for (var i = 0; i < 5; i++) _key('nav-$i')];
        final widths = {
          for (final t in tabs) tester.getSize(t).width.toStringAsFixed(2),
        };
        expect(widths, hasLength(1), reason: 'equal widths');

        final labels = [
          HomeStrings.navHome,
          HomeStrings.navEvents,
          HomeStrings.navCreate,
          HomeStrings.navMessages,
          HomeStrings.navFriends,
        ];
        final bottoms = <String>{};
        for (final (i, label) in labels.indexed) {
          final text = find.descendant(of: tabs[i], matching: find.text(label));
          expect(tester.widget<Text>(text).maxLines, 1);
          expect(tester.widget<Text>(text).softWrap, isFalse);
          final paragraph = tester.renderObject<RenderParagraph>(text);
          expect(paragraph.didExceedMaxLines, isFalse, reason: label);
          bottoms.add(tester.getRect(text).bottom.toStringAsFixed(1));
        }
        // All labels, "Oluştur" included, on one line.
        expect(bottoms, hasLength(1));

        Color? iconColor(int tab) => tester
            .widget<Icon>(
              find.descendant(of: tabs[tab], matching: find.byType(Icon)),
            )
            .color;
        expect(iconColor(0), AppBottomNav.selectedColor);
        expect(iconColor(1), AppBottomNav.unselectedColor);
        expect(iconColor(3), AppBottomNav.unselectedColor);
        expect(iconColor(4), AppBottomNav.unselectedColor);

        // The button: centered on its slot, inside the bar.
        final button = tester.getRect(_key('nav-create-button'));
        final bar = tester.getRect(_key('bottom-nav-bar'));
        expect(button.center.dx, closeTo(tester.getCenter(tabs[2]).dx, 0.5));
        expect(button.top, greaterThanOrEqualTo(bar.top));
        expect(button.bottom, lessThan(bar.bottom));
        expect(button.width, AppBottomNav.createSize);

        // The badge: capped, inside the bar.
        expect(
          find.descendant(of: tabs[4], matching: find.text('9+')),
          findsOneWidget,
        );
        final badge = tester.getRect(
          _key('tab-badge-${HomeStrings.navFriends}'),
        );
        expect(badge.top, greaterThanOrEqualTo(bar.top));
        expect(badge.right, lessThanOrEqualTo(bar.right));

        await tester.tap(find.text(HomeStrings.navEvents));
        await tester.pumpAndSettle();
        expect(iconColor(1), AppBottomNav.selectedColor);
        expect(iconColor(0), AppBottomNav.unselectedColor);
      });

      testWidgets('nav: 48 dp targets and semantics with the badge count', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await pump(tester);
        for (var i = 0; i < 5; i++) {
          final size = tester.getSize(_key('nav-$i'));
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }
        expect(
          tester.getSemantics(_key('nav-0')),
          isSemantics(
            label: HomeStrings.navHome,
            isButton: true,
            isSelected: true,
          ),
        );
        expect(
          tester.getSemantics(_key('nav-4')),
          isSemantics(
            label: HomeStrings.navWithBadge(HomeStrings.navFriends, 15),
            isButton: true,
            isSelected: false,
          ),
        );
        semantics.dispose();
      });

      testWidgets('nav: the indicator moves under each tab', (tester) async {
        await pump(tester);
        Rect indicator() => tester.getRect(_key('nav-indicator'));
        for (final (i, label) in [
          (1, HomeStrings.navEvents),
          (3, HomeStrings.navMessages),
          (4, HomeStrings.navFriends),
          (0, HomeStrings.navHome),
        ]) {
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
          expect(
            indicator().center.dx,
            closeTo(tester.getCenter(_key('nav-$i')).dx, 0.5),
            reason: label,
          );
        }
        // The pill wraps the icon only; the label stays below it.
        final home = _key('nav-0');
        final icon = tester.getRect(
          find.descendant(of: home, matching: find.byType(Icon)),
        );
        final label = tester.getRect(
          find.descendant(of: home, matching: find.text(HomeStrings.navHome)),
        );
        expect(indicator().center.dy, closeTo(icon.center.dy, 0.5));
        expect(indicator().bottom, lessThanOrEqualTo(label.top));
        // On "Oluştur" the pill fades out; the button shows a ring.
        await tester.tap(find.byTooltip(HomeStrings.createEvent));
        await tester.pumpAndSettle();
        final opacity = tester.widget<AnimatedOpacity>(
          find.descendant(
            of: _key('nav-indicator'),
            matching: find.byType(AnimatedOpacity),
          ),
        );
        expect(opacity.opacity, 0);
      });

      testWidgets('nav: floating above the system inset; page padding', (
        tester,
      ) async {
        const inset = 34.0;
        tester.view.padding = const FakeViewPadding(bottom: inset * 3);
        tester.view.viewPadding = const FakeViewPadding(bottom: inset * 3);
        addTearDown(tester.view.resetPadding);
        addTearDown(tester.view.resetViewPadding);
        await pump(tester);
        final size = config.size;
        final bar = tester.getRect(_key('bottom-nav-bar'));
        expect(bar.left, AppBottomNav.sideMargin);
        expect(bar.right, size.width - AppBottomNav.sideMargin);
        expect(bar.bottom, size.height - inset - AppBottomNav.bottomMargin);
        expect(bar.height, AppBottomNav.barHeight);
        // The fade behind the bar reaches the screen's bottom edge.
        expect(tester.getRect(_key('bottom-nav')).bottom, size.height);

        // Inside a tab, the page's bottom padding is the whole nav.
        await tester.tap(find.text(HomeStrings.navEvents));
        await tester.pumpAndSettle();
        final page = tester.element(
          find.byKey(const PageStorageKey('events-list')),
        );
        expect(
          MediaQuery.paddingOf(page).bottom,
          closeTo(AppBottomNav.extent + inset, 0.5),
        );
        expect(
          AppSpacing.scrollBottom(page),
          closeTo(AppSpacing.xxl + AppBottomNav.extent + inset, 0.5),
        );
      });

      testWidgets('nav: hidden while the keyboard is open', (tester) async {
        await pump(tester);
        expect(_key('bottom-nav'), findsOneWidget);
        tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        expect(_key('bottom-nav'), findsNothing);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(_key('bottom-nav'), findsOneWidget);
      });

      testWidgets('nav: lists end above the bar', (tester) async {
        final backend = TestBackend();
        await tester.runAsync(() async {
          for (var i = 1; i <= 10; i++) {
            await backend.events.createEvent(
              EventDraft(title: 'Buluşma $i', category: EventCategory.other),
              userId: 'user-2',
            );
          }
        });
        await pump(tester, backend: backend);
        await tester.tap(find.text(HomeStrings.navEvents));
        await tester.pumpAndSettle();
        await tester.drag(
          find.byKey(const PageStorageKey('events-list')),
          const Offset(0, -5000),
        );
        await tester.pumpAndSettle();
        final last = find.byType(EventCard).last;
        expect(
          tester.getRect(last).bottom,
          lessThanOrEqualTo(tester.getRect(_key('bottom-nav-bar')).top),
        );
      });

      testWidgets('Supabase-mode flags: no bell, no friends badge', (
        tester,
      ) async {
        await pump(
          tester,
          overrides: [
            capabilitiesProvider.overrideWithValue(Capabilities.supabase7b),
          ],
        );
        expect(tester.takeException(), isNull);
        expect(_key('header-notifications'), findsNothing);
        expect(
          find.byKey(const ValueKey('tab-badge-${HomeStrings.navFriends}')),
          findsNothing,
        );
        expect(find.byType(HomeShell), findsOneWidget);
        expect(_key('nav-4'), findsOneWidget);
      });
    });
  }
}
