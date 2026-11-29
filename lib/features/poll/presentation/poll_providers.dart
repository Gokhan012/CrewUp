import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/app_config.dart';

import '../../events/presentation/events_providers.dart';
import '../data/fake_poll_repository.dart';
import '../data/poll_repository.dart';
import '../data/supabase_poll_repository.dart';
import '../domain/time_option.dart';

/// The poll backend: Supabase in Supabase mode, the fake otherwise.
final pollRepositoryProvider = Provider<PollRepository>((ref) {
  if (ref.watch(appConfigProvider).isSupabase) {
    return SupabasePollRepository(Supabase.instance.client);
  }
  final repository = FakePollRepository(
    events: ref.watch(fakeEventRepositoryProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final pollOptionsProvider = StreamProvider.autoDispose
    .family<List<TimeOption>, String>(
      (ref, eventId) => ref.watch(pollRepositoryProvider).watchOptions(eventId),
    );

final pollVotesProvider = StreamProvider.autoDispose
    .family<List<TimeVote>, String>(
      (ref, eventId) => ref.watch(pollRepositoryProvider).watchVotes(eventId),
    );
