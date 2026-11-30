import 'package:etkinlik_organizatoru/core/capabilities.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_providers.dart';
import 'package:etkinlik_organizatoru/features/friends/presentation/friends_providers.dart';
import 'package:etkinlik_organizatoru/features/highlights/presentation/highlights_providers.dart';
import 'package:etkinlik_organizatoru/features/profile/domain/profile_stats.dart';
import 'package:etkinlik_organizatoru/features/profile/presentation/profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_app.dart';

void main() {
  late TestBackend backend;

  setUp(() async {
    backend = TestBackend();
    await backend.auth.signIn(
      email: 'ece@ornek.com',
      password: fakeSeedPassword,
    );
  });

  ProviderContainer container({List<Override> overrides = const []}) {
    final c = ProviderContainer(
      overrides: [...backend.overrides, ...overrides],
      retry: (_, _) => null,
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<AsyncValue<Map<ProfileStat, int>>> stats(ProviderContainer c) async {
    c.listen(profileStatsProvider, (_, _) {});
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    return c.read(profileStatsProvider);
  }

  test('fake mode: counts from the repositories', () async {
    final value = (await stats(container())).requireValue;
    final events = await backend.events.watchMyEvents('user-1').first;
    var done = 0;
    for (final e in events) {
      final tasks = await backend.tasks.watchTasks(e.event.id).first;
      done += tasks.where((t) => t.assigneeId == 'user-1' && t.done).length;
    }
    expect(value, {
      ProfileStat.events: events.length,
      ProfileStat.owned: events
          .where((e) => e.event.ownerId == 'user-1')
          .length,
      ProfileStat.doneTasks: done,
      ProfileStat.friends: 2,
    });
    expect(value[ProfileStat.owned], greaterThan(0));
    expect(done, greaterThan(0));
  });

  test('Supabase flags: friends are never read', () async {
    final value = await stats(
      container(
        overrides: [
          capabilitiesProvider.overrideWithValue(Capabilities.supabase7b),
          friendsOverviewProvider.overrideWith(
            (ref) => throw StateError('read'),
          ),
        ],
      ),
    );
    expect(value.requireValue.keys, [
      ProfileStat.events,
      ProfileStat.owned,
      ProfileStat.doneTasks,
    ]);
  });

  test('tasks off: tasks are never read', () async {
    final value = await stats(
      container(
        overrides: [
          capabilitiesProvider.overrideWithValue(eventsOnlyCapabilities),
          myTasksProvider.overrideWith((ref) => throw StateError('read')),
        ],
      ),
    );
    expect(value.requireValue.keys, [ProfileStat.events, ProfileStat.owned]);
  });

  test('finishing a task raises the count', () async {
    final c = container();
    final before = (await stats(c)).requireValue[ProfileStat.doneTasks]!;
    final open = (await backend.tasks.watchTasks('event-1').first).firstWhere(
      (t) => !t.done && t.assigneeId == null,
    );
    await backend.tasks.claimTask(open.id, userId: 'user-1');
    await backend.tasks.setDone(open.id, true, userId: 'user-1');
    expect((await stats(c)).requireValue[ProfileStat.doneTasks], before + 1);
  });

  test('a failing source is an error', () async {
    final value = await stats(
      container(
        overrides: [
          myEventsProvider.overrideWith((ref) => Stream.error(Exception('x'))),
        ],
      ),
    );
    expect(value.hasError, isTrue);
  });
}
