import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/config_error_app.dart';
import 'core/app_config.dart';
import 'core/logging/boot_check.dart';
import 'features/auth/domain/password_recovery.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final ofl = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Plus Jakarta Sans'], ofl);
  });
  await initializeDateFormatting('tr_TR');

  final config = AppConfig.fromEnvironment();
  if (!config.canRun(release: kReleaseMode)) {
    runApp(const ConfigErrorApp());
    return;
  }
  if (config.isSupabase) {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.publishableKey,
      authOptions: const FlutterAuthClientOptions(
        detectSessionInUriPredicate: PasswordResetLink.accepts,
      ),
    );
  }
  runApp(
    ProviderScope(
      overrides: [appConfigProvider.overrideWithValue(config)],
      child: const EtkinlikApp(),
    ),
  );
  if (kDebugMode) {
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(runBootCheck(config)),
    );
  }
}
