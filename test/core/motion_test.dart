import 'package:etkinlik_organizatoru/app/router.dart';
import 'package:etkinlik_organizatoru/core/motion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

/// Every GoRoute below [routes], depth first.
Iterable<GoRoute> _goRoutes(List<RouteBase> routes) sync* {
  for (final route in routes) {
    if (route is GoRoute) yield route;
    yield* _goRoutes(route.routes);
  }
}

GoRouterState _state(GoRouter router, String path) => GoRouterState(
  router.configuration,
  uri: Uri.parse('/x'),
  matchedLocation: '/x',
  fullPath: path,
  pathParameters: const {'id': 'event-1', 'expenseId': 'e1'},
  pageKey: ValueKey(path),
);

/// Builds a page of [motion] under a MediaQuery with [disableAnimations].
Future<MotionPage<void>> _page(
  WidgetTester tester, {
  required bool disableAnimations,
  PageMotion motion = PageMotion.push,
}) async {
  late Page<void> page;
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Builder(
        builder: (context) {
          page = motionPage((_) => const SizedBox(), motion: motion)(
            context,
            _state(GoRouter(routes: []), '/x'),
          );
          return const SizedBox();
        },
      ),
    ),
  );
  return page as MotionPage<void>;
}

void main() {
  testWidgets('every route uses the shared MotionPage transition', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    final context = tester.element(find.byType(Navigator).first);
    final router = ProviderScope.containerOf(context).read(routerProvider);
    final routes = _goRoutes(router.configuration.routes).toList();
    expect(routes.length, greaterThan(20));
    for (final route in routes) {
      expect(route.builder, isNull, reason: route.path);
      expect(route.pageBuilder, isNotNull, reason: route.path);
      final page = route.pageBuilder!(context, _state(router, route.path));
      expect(page, isA<MotionPage<void>>(), reason: route.path);
    }
  });

  testWidgets('tabs fade through; create event and viewers slide up', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    final context = tester.element(find.byType(Navigator).first);
    final router = ProviderScope.containerOf(context).read(routerProvider);
    PageMotion motionOf(String path) {
      final route = _goRoutes(router.configuration.routes)
          .firstWhere((r) => r.path == path);
      return (route.pageBuilder!(
        context,
        _state(router, path),
      ) as MotionPage<void>).motion;
    }

    for (final tab in ['/home', '/events', '/friends', '/create']) {
      expect(motionOf(tab), PageMotion.fadeThrough, reason: tab);
    }
    for (final modal in ['/create-event', 'viewer', 'stories']) {
      expect(motionOf(modal), PageMotion.modal, reason: modal);
    }
    expect(motionOf('poll'), PageMotion.push);
  });

  testWidgets('reduced motion: zero-duration transitions', (tester) async {
    final reduced = await _page(tester, disableAnimations: true);
    expect(reduced.transitionDuration, Duration.zero);
    expect(reduced.reverseTransitionDuration, Duration.zero);

    final normal = await _page(tester, disableAnimations: false);
    expect(normal.transitionDuration, Motion.medium);
    final modal = await _page(
      tester,
      disableAnimations: false,
      motion: PageMotion.modal,
    );
    expect(modal.transitionDuration, Motion.long);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Builder(
          builder: (context) {
            expect(Motion.duration(context, Motion.long), Duration.zero);
            return const SizedBox();
          },
        ),
      ),
    );
  });

  test('motion constants', () {
    expect(Motion.short, const Duration(milliseconds: 150));
    expect(Motion.medium, const Duration(milliseconds: 250));
    expect(Motion.long, const Duration(milliseconds: 400));
    expect(Motion.enter, Curves.easeOutCubic);
    expect(Motion.exit, Curves.easeInCubic);
  });
}
