import 'dart:io';

import 'package:etkinlik_organizatoru/core/capabilities.dart';
import 'package:etkinlik_organizatoru/core/core_strings.dart';
import 'package:etkinlik_organizatoru/features/profile/domain/profile_name.dart';
import 'package:etkinlik_organizatoru/features/profile/domain/profile_stats.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_app.dart';

void main() {
  group('ProfileName', () {
    test('1 to 100 characters once trimmed', () {
      expect(ProfileName.validate(''), ProfileNameError.required);
      expect(ProfileName.validate('   '), ProfileNameError.required);
      expect(ProfileName.validate('E'), isNull);
      expect(ProfileName.validate('a' * 100), isNull);
      expect(ProfileName.validate('  ${'a' * 100}  '), isNull);
      expect(ProfileName.validate('a' * 101), ProfileNameError.tooLong);
    });

    test('counts code points, like char_length()', () {
      expect(ProfileName.length('👋' * 100), 100);
      expect(ProfileName.validate('👋' * 100), isNull);
      expect(ProfileName.validate('Şule Işık'), isNull);
    });
  });

  group('visibleProfileStats', () {
    test('fake mode: all four', () {
      expect(visibleProfileStats(Capabilities.all), ProfileStat.values);
    });

    test('Supabase mode: no friends', () {
      expect(visibleProfileStats(Capabilities.supabase7b), [
        ProfileStat.events,
        ProfileStat.owned,
        ProfileStat.doneTasks,
      ]);
    });

    test('every flag off: only events', () {
      expect(visibleProfileStats(eventsOnlyCapabilities), [
        ProfileStat.events,
        ProfileStat.owned,
      ]);
    });
  });

  test('the version shown is the one in pubspec.yaml', () {
    final version = RegExp(
      r'^version: ([\d.]+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(CoreStrings.appVersion, version);
  });
}
