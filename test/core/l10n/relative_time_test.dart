import 'package:bitpocket/core/clock.dart';
import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final now = DateTime(2026, 12, 10, 12);

  Future<String> shown(
    WidgetTester tester,
    Duration ago, {
    Locale locale = const Locale('en'),
  }) async {
    late String text;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clockProvider.overrideWithValue(() => now)],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              text = formatRelativeTime(context, now.subtract(ago));
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    return text;
  }

  for (final (ago, text) in [
    (const Duration(seconds: 59), 'now'),
    (const Duration(minutes: 1), '1 min ago'),
    (const Duration(minutes: 59), '59 min ago'),
    (const Duration(hours: 1), '1 h ago'),
    (const Duration(hours: 23, minutes: 59), '23 h ago'),
    (const Duration(days: 1), '1 d ago'),
    (const Duration(days: 6, hours: 23), '6 d ago'),
    (const Duration(days: 7), 'Dec 3, 2026'),
  ]) {
    testWidgets('$ago ago reads "$text"', (tester) async {
      expect(await shown(tester, ago), text);
    });
  }

  testWidgets('a moment in the future reads "now"', (tester) async {
    expect(await shown(tester, const Duration(minutes: -5)), 'now');
  });

  for (final (ago, text) in [
    (const Duration(seconds: 5), 'agora'),
    (const Duration(minutes: 5), 'há 5 min'),
    (const Duration(hours: 3), 'há 3 h'),
    (const Duration(days: 2), 'há 2 d'),
    (const Duration(days: 7), '3 de dez. de 2026'),
  ]) {
    testWidgets('in Brazilian Portuguese $ago ago reads "$text"', (
      tester,
    ) async {
      final shownText = await shown(
        tester,
        ago,
        locale: const Locale('pt', 'BR'),
      );

      expect(shownText, text);
    });
  }
}
