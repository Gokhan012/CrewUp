import 'package:etkinlik_organizatoru/app/app.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_repository.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('app resolves to tr_TR with Turkish Material texts', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(delay: Duration.zero),
          ),
        ],
        child: const EtkinlikApp(),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(Scaffold).first);
    expect(Localizations.localeOf(context), const Locale('tr', 'TR'));
    expect(MaterialLocalizations.of(context).copyButtonLabel, 'Kopyala');
    expect(MaterialLocalizations.of(context).pasteButtonLabel, 'Yapıştır');
  });
}
