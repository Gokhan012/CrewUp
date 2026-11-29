import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppMode {
  /// In-memory fakes (plain `flutter run`, all tests).
  fake,

  /// Real backend (`--dart-define-from-file=env.json`).
  supabase,

  /// Only one of the two values is set.
  misconfigured,
}

/// Backend settings from the dart-defines. Values are never logged.
class AppConfig {
  const AppConfig({required this.supabaseUrl, required this.publishableKey});

  /// Reads `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` from the
  /// dart-defines (`--dart-define-from-file=env.json`).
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

  bool get isSupabase => mode == AppMode.supabase;
}

/// Overridden in main() with the real config; fake mode by default (tests).
final appConfigProvider = Provider<AppConfig>((ref) => AppConfig.fake);
