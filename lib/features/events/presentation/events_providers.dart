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

/// In-memory events "database", shared with the other fakes (the poll
/// writes the chosen time into it). Gone in the Supabase step.
final fakeEventRepositoryProvider = Provider<FakeEventRepository>((ref) {
  final repository = FakeEventRepository(
    users: ref.watch(fakeUserStoreProvider),
    notifications: ref.watch(fakeNotificationStoreProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

/// The events backend: Supabase in Supabase mode, the fake otherwise.
final eventRepositoryProvider = Provider<EventRepository>(
  (ref) => ref.watch(appConfigProvider).isSupabase
      ? SupabaseEventRepository(Supabase.instance.client)
      : ref.watch(fakeEventRepositoryProvider),
);

/// The signed-in user's events; follows user switches.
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

/// The chips of the "Etkinlikler" tab.
enum EventsFilter { all, owned, joined }

/// The chosen chip; the profile stats set it before opening the tab.
/// Reset on user switch.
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
