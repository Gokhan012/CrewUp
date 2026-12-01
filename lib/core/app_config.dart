import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppMode { fake, supabase, misconfigured }

class AppConfig {
  const AppConfig({required this.supabaseUrl, required this.publishableKey});

  factory AppConfig.fromEnvironment() => const AppConfig(
    supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
    publishableKey: String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
  );

  static const fake = AppConfig(supabaseUrl: '', publishableKey: '');

  final String supabaseUrl;
  final String publishableKey;

  AppMode get mode {
    final hasUrl = supabaseUrl.trim().isNotEmpty;
    final hasKey = publishableKey.trim().isNotEmpty;
    if (hasUrl && hasKey) return AppMode.supabase;
    if (!hasUrl && !hasKey) return AppMode.fake;
    return AppMode.misconfigured;
  }

  bool canRun({required bool release}) => switch (mode) {
    AppMode.supabase => true,
    AppMode.fake => !release,
    AppMode.misconfigured => false,
  };

  bool get isSupabase => mode == AppMode.supabase;
}

final appConfigProvider = Provider<AppConfig>((ref) => AppConfig.fake);
