import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_config.dart';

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

  final bool tasks;
  final bool expenses;

  final bool album;
  final bool summary;

  final bool memoryStories;

  final bool notifications;

  final bool friends;

  final bool avatarPhotos;
}

final capabilitiesProvider = Provider<Capabilities>(
  (ref) => ref.watch(appConfigProvider).isSupabase
      ? Capabilities.supabase7b
      : Capabilities.all,
);
