import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_config.dart';

/// Features that are visible. In Supabase mode only what already has a
/// real backend is shown (auth, profiles, events, poll and tasks); fake
/// mode shows everything. A flag goes away once its feature is on
/// Supabase too; friends and messages stay off until their own step.
class Capabilities {
  const Capabilities({
    required this.poll,
    required this.tasks,
    required this.expenses,
    required this.album,
    required this.summary,
    required this.memoryStories,
    required this.notifications,
    required this.friends,
    required this.avatarPhotos,
  });

  /// Fake mode: every feature.
  static const all = Capabilities(
    poll: true,
    tasks: true,
    expenses: true,
    album: true,
    summary: true,
    memoryStories: true,
    notifications: true,
    friends: true,
    avatarPhotos: true,
  );

  /// Supabase mode after step 7b: poll and tasks added.
  static const supabase7b = Capabilities(
    poll: true,
    tasks: true,
    expenses: false,
    album: false,
    summary: false,
    memoryStories: false,
    notifications: false,
    friends: false,
    avatarPhotos: false,
  );

  final bool poll;

  /// Also the template option on the create form.
  final bool tasks;
  final bool expenses;

  /// Album card and the home "Anılar" row.
  final bool album;
  final bool summary;

  /// Memory stories and their home card.
  final bool memoryStories;

  /// Bell and notifications screen.
  final bool notifications;

  /// Friends, suggestions and direct messages: fake mode only until step
  /// 7e; off, the "Arkadaşlar" tab shows "Yakında" and the friends parts
  /// of "Oluştur" are hidden.
  final bool friends;

  /// Picking a profile photo: off until there is a storage bucket for
  /// avatars; initials are shown instead.
  final bool avatarPhotos;
}

final capabilitiesProvider = Provider<Capabilities>(
  (ref) => ref.watch(appConfigProvider).isSupabase
      ? Capabilities.supabase7b
      : Capabilities.all,
);
