import 'package:etkinlik_organizatoru/core/core_strings.dart';
import 'package:etkinlik_organizatoru/core/widgets/async_value_view.dart';
import 'package:etkinlik_organizatoru/core/widgets/press_scale.dart';
import 'package:etkinlik_organizatoru/core/widgets/skeleton.dart';
import 'package:etkinlik_organizatoru/core/widgets/trailing_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Shared widgets of the design-consistency pass (step 8c).

Widget _app(Widget child, {bool disableAnimations = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: disableAnimations),
  child: MaterialApp(home: Scaffold(body: child)),
);

final _failing = StreamProvider<int>((ref) => Stream.error(Exception('x')));

void main() {
  testWidgets('skeleton pulses a few times, then stops', (tester) async {
    await tester.pumpWidget(_app(const SkeletonList()));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    final end = Skeleton.pulseDuration * (Skeleton.pulses + 1);
    for (
      var t = Duration.zero;
      t < end;
      t += const Duration(milliseconds: 50)
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('skeleton stays still with reduced motion', (tester) async {
    await tester.pumpWidget(
      _app(const SkeletonList(), disableAnimations: true),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a load error shows (with retry) while Riverpod retries', (
    tester,
  ) async {
    var retried = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: _app(
          Consumer(
            builder: (context, ref, _) => AsyncValueView(
              value: ref.watch(_failing),
              errorMessage: 'Yüklenemedi.',
              onRetry: () => retried++,
              data: (value) => Text('$value'),
            ),
          ),
        ),
      ),
    );
    // Long enough for the first automatic retry to start.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(CoreStrings.loadErrorTitle), findsOneWidget);
    expect(find.text('Yüklenemedi.'), findsOneWidget);
    await tester.tap(find.text(CoreStrings.retry));
    expect(retried, 1);
    // Dispose the scope so no retry timer outlives the test.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('press scale shrinks to 97% while pressed', (tester) async {
    await tester.pumpWidget(
      _app(
        Center(
          child: PressScale(
            child: InkWell(onTap: () {}, child: const Text('Kart')),
          ),
        ),
      ),
    );
    double scale() =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;
    expect(scale(), 1);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Kart')),
    );
    await tester.pump();
    expect(scale(), PressScale.pressedScale);
    await gesture.up();
    await tester.pump(PressScale.duration);
    expect(scale(), 1);
  });

  testWidgets('trailing row: the title gets the width the trailing part '
      'does not need', (tester) async {
    await tester.pumpWidget(
      _app(
        const SizedBox(
          width: 300,
          child: TrailingRow(
            main: Text('Başlık', key: Key('main')),
            trailing: SizedBox(width: 40, height: 20),
          ),
        ),
      ),
    );
    // 300 - 40 (trailing) - 8 (gap); an even split would leave ~146.
    expect(tester.getSize(find.byKey(const Key('main'))).width, 252);
  });
}
