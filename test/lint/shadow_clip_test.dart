import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/features/create/domain/create_wizard.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:etkinlik_organizatoru/features/messages/domain/message.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

// Shadows cut into rectangles (step 8f): the test renderer does not blur
// shadows, so this looks at the render tree instead of pixels. A shadow
// must not be drawn by an Ink decoration (the Material's ink layer clips
// it), and a shadowed box must not sit inside a clip (ClipRect/RRect/Oval/
// Path, a clipping Material or PhysicalModel) that cuts its shadow. Use
// AppCard: shadow outside, clip inside.

/// The global rectangle the shadows of [box] paint into, or null.
Rect? _shadowRect(RenderDecoratedBox box) {
  final decoration = box.decoration;
  if (decoration is! BoxDecoration) return null;
  final shadows = decoration.boxShadow;
  if (shadows == null || shadows.isEmpty || !box.hasSize) return null;
  final local = Offset.zero & box.size;
  Rect? rect;
  for (final s in shadows) {
    final r = local.shift(s.offset).inflate(s.spreadRadius + s.blurRadius);
    rect = rect == null ? r : rect.expandToInclude(r);
  }
  return MatrixUtils.transformRect(box.getTransformTo(null), rect!);
}

bool _clips(RenderObject o) => switch (o) {
  RenderClipRect(:final clipBehavior) ||
  RenderClipRRect(:final clipBehavior) ||
  RenderClipOval(:final clipBehavior) ||
  RenderClipPath(:final clipBehavior) ||
  RenderPhysicalModel(:final clipBehavior) ||
  RenderPhysicalShape(:final clipBehavior) => clipBehavior != Clip.none,
  _ => false,
};

/// Every cut shadow in the current tree, described.
List<String> shadowClipViolations(WidgetTester tester) {
  final problems = <String>[];
  for (final ink in tester.widgetList<Ink>(
    find.byType(Ink, skipOffstage: false),
  )) {
    final d = ink.decoration;
    if (d is BoxDecoration && (d.boxShadow?.isNotEmpty ?? false)) {
      problems.add('Ink with a shadow: ${ink.child.runtimeType}');
    }
  }
  void visit(RenderObject o) {
    if (o is RenderDecoratedBox && o.attached) {
      final shadow = _shadowRect(o);
      if (shadow != null) {
        for (RenderObject? a = o.parent; a != null; a = a.parent) {
          if (a is! RenderBox || !_clips(a) || !a.hasSize) continue;
          final clip = MatrixUtils.transformRect(
            a.getTransformTo(null),
            Offset.zero & a.size,
          ).inflate(0.5);
          if (!clip.contains(shadow.topLeft) ||
              !clip.contains(shadow.bottomRight)) {
            problems.add(
              'Shadow of ${o.debugCreator} cut by ${a.runtimeType} '
              '(${a.debugCreator})',
            );
            break;
          }
        }
      }
    }
    o.visitChildren(visit);
  }

  for (final view in tester.binding.renderViews) {
    view.visitChildren(visit);
  }
  return problems;
}

Future<void> _tab(WidgetTester t, String label) async {
  await t.tap(find.text(label));
  await t.pumpAndSettle();
}

void main() {
  group('the detector', () {
    testWidgets('finds a shadow cut by a clipping Material', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: Material(
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: 200,
                height: 100,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  boxShadow: [BoxShadow(blurRadius: 12, offset: Offset(0, 4))],
                ),
              ),
            ),
          ),
        ),
      );
      expect(shadowClipViolations(tester), isNotEmpty);
    });

    testWidgets('finds an Ink with a shadow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: Material(
              child: Ink(
                width: 100,
                height: 100,
                decoration: const BoxDecoration(
                  boxShadow: [BoxShadow(blurRadius: 8)],
                ),
              ),
            ),
          ),
        ),
      );
      expect(shadowClipViolations(tester), isNotEmpty);
    });

    testWidgets('accepts a shadow outside the clip', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                boxShadow: [BoxShadow(blurRadius: 12, offset: Offset(0, 4))],
              ),
              child: Material(
                clipBehavior: Clip.antiAlias,
                borderRadius: BorderRadius.circular(20),
                child: const SizedBox(width: 200, height: 100),
              ),
            ),
          ),
        ),
      );
      expect(shadowClipViolations(tester), isEmpty);
    });
  });

  // Every screen with cards, as Ece (owner of the picnic, member of more).
  final screens = <(String, Future<void> Function(WidgetTester))>[
    ('home', (t) async {}),
    (
      'home, scrolled',
      (t) async {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -700));
        await t.pumpAndSettle();
      },
    ),
    ('events', (t) => _tab(t, HomeStrings.navEvents)),
    ('create hub', (t) => _tab(t, HomeStrings.navCreate)),
    ('friends', (t) => _tab(t, HomeStrings.navFriends)),
    ('event detail', (t) => pushRoute(t, AppRoutes.event('event-1'))),
    (
      'event detail, scrolled',
      (t) async {
        await pushRoute(t, AppRoutes.event('event-1'));
        await t.drag(find.byType(Scrollable).last, const Offset(0, -900));
        await t.pumpAndSettle();
      },
    ),
    ('finished event', (t) => pushRoute(t, AppRoutes.event('event-5'))),
    ('poll', (t) => pushRoute(t, AppRoutes.eventPoll('event-1'))),
    ('tasks', (t) => pushRoute(t, AppRoutes.eventTasks('event-1'))),
    ('expenses', (t) => pushRoute(t, AppRoutes.eventExpenses('event-1'))),
    (
      'expenses, payments',
      (t) => pushRoute(t, AppRoutes.eventExpenses('event-1', tab: 2)),
    ),
    ('album', (t) => pushRoute(t, AppRoutes.eventAlbum('event-1'))),
    ('summary', (t) => pushRoute(t, AppRoutes.eventSummary('event-5'))),
    ('memories', (t) => pushRoute(t, AppRoutes.memories)),
    ('notifications', (t) => pushRoute(t, AppRoutes.notifications)),
    ('search', (t) => pushRoute(t, AppRoutes.search)),
    ('friend detail', (t) => pushRoute(t, AppRoutes.friend('user-2'))),
    ('blocked', (t) => pushRoute(t, AppRoutes.blockedUsers)),
    ('messages', (t) => pushRoute(t, AppRoutes.messages)),
    (
      'chat',
      (t) =>
          pushRoute(t, AppRoutes.chat(Conversation.idFor('user-1', 'user-2'))),
    ),
    for (final step in WizardStep.values)
      ('wizard ${step.name}', (t) => openWizardAt(t, step)),
  ];

  for (final (name, open) in screens) {
    testWidgets('no cut shadows: $name', (tester) async {
      await pumpTestApp(
        tester,
        signedInAs: 'ece@ornek.com',
        size: const Size(411, 891),
      );
      await open(tester);
      await tester.pumpAndSettle();
      expect(shadowClipViolations(tester), isEmpty);
    });
  }
}
