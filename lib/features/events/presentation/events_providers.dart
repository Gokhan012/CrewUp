import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/app_config.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../notifications/presentation/notifications_providers.dart';
import '../data/event_repository.dart';
import '../data/fake_event_repository.dart';
import '../data/supabase_event_repository.dart';
import '../domain/event.dart';
import '../domain/event_member.dart';

final fakeEventRepositoryProvider = Provider<FakeEventRepository>((ref) {
  final repository = FakeEventRepository(
    users: ref.watch(fakeUserStoreProvider),
    notifications: ref.watch(fakeNotificationStoreProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final eventRepositoryProvider = Provider<EventRepository>(
  (ref) => ref.watch(appConfigProvider).isSupabase
      ? SupabaseEventRepository(Supabase.instance.client)
      : ref.watch(fakeEventRepositoryProvider),
);

final myEventsProvider = StreamProvider.autoDispose<List<MyEvent>>((ref) {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return Stream.value(const []);
  return ref.watch(eventRepositoryProvider).watchMyEvents(userId);
});

final eventProvider = StreamProvider.autoDispose.family<Event?, String>(
  (ref, eventId) => ref.watch(eventRepositoryProvider).watchEvent(eventId),
);

final eventMembersProvider = StreamProvider.autoDispose
    .family<List<EventMember>, String>(
      (ref, eventId) =>
          ref.watch(eventRepositoryProvider).watchMembers(eventId),
    );

enum EventsFilter { all, owned, joined }

final eventsFilterProvider =
    NotifierProvider<EventsFilterNotifier, EventsFilter>(
      EventsFilterNotifier.new,
    );

class EventsFilterNotifier extends Notifier<EventsFilter> {
  @override
  EventsFilter build() {
    ref.watch(currentUserProvider.select((u) => u?.id));
    return EventsFilter.all;
  }

  void show(EventsFilter filter) => state = filter;
}
