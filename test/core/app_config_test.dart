import 'package:etkinlik_organizatoru/core/app_config.dart';
import 'package:etkinlik_organizatoru/core/capabilities.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const url = 'https://example.supabase.co';
  const key = 'sb_publishable_test';

  group('AppConfig.mode', () {
    test('both values: Supabase', () {
      const config = AppConfig(supabaseUrl: url, publishableKey: key);
      expect(config.mode, AppMode.supabase);
      expect(config.isSupabase, isTrue);
    });

    test('none: fake', () {
      expect(AppConfig.fake.mode, AppMode.fake);
      expect(
        const AppConfig(supabaseUrl: ' ', publishableKey: '').mode,
        AppMode.fake,
      );
    });

    test('only one: misconfigured', () {
      expect(
        const AppConfig(supabaseUrl: url, publishableKey: '').mode,
        AppMode.misconfigured,
      );
      expect(
        const AppConfig(supabaseUrl: '', publishableKey: key).mode,
        AppMode.misconfigured,
      );
    });

    test('a release build never runs on fake data', () {
      const supabase = AppConfig(supabaseUrl: url, publishableKey: key);
      const half = AppConfig(supabaseUrl: url, publishableKey: '');
      expect(supabase.canRun(release: true), isTrue);
      expect(supabase.canRun(release: false), isTrue);
      expect(AppConfig.fake.canRun(release: true), isFalse);
      expect(AppConfig.fake.canRun(release: false), isTrue);
      expect(half.canRun(release: true), isFalse);
      expect(half.canRun(release: false), isFalse);
    });

    test('tests run without dart-defines: fake mode', () {
      expect(AppConfig.fromEnvironment().mode, AppMode.fake);
    });
  });

  group('capabilities', () {
    Capabilities read(AppConfig config) {
      final container = ProviderContainer(
        overrides: [appConfigProvider.overrideWithValue(config)],
      );
      addTearDown(container.dispose);
      return container.read(capabilitiesProvider);
    }

    test('fake mode shows everything', () {
      final can = read(AppConfig.fake);
      expect([
        can.poll,
        can.tasks,
        can.expenses,
        can.album,
        can.summary,
        can.memoryStories,
        can.notifications,
        can.avatarPhotos,
      ], everyElement(isTrue));
    });

    test('Supabase mode shows everything too', () {
      final can = read(const AppConfig(supabaseUrl: url, publishableKey: key));
      expect(can, same(Capabilities.all));
    });
  });
}
