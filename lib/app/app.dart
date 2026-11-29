import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core_strings.dart';
import 'router.dart';
import 'theme/app_theme.dart';

const appLocale = Locale('tr', 'TR');

class EtkinlikApp extends ConsumerWidget {
  const EtkinlikApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: CoreStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      // Turkish only: system texts (copy/paste, pickers) follow this locale.
      locale: appLocale,
      supportedLocales: const [appLocale],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
