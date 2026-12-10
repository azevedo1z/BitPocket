import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  /// [value] as the app shows it on a device set to [locale].
  Future<String> formatted(
    WidgetTester tester,
    Locale locale,
    DateTime value,
  ) async {
    late String text;
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            text = formatDateTime(context, value);
            return const SizedBox();
          },
        ),
      ),
    );
    return text;
  }

  // Times are given on the device's own clock, so the expectations hold in
  // any host time zone.
  final afternoon = DateTime(2026, 12, 4, 15, 30);

  for (final (locale, expected) in [
    (const Locale('en'), 'Dec 4, 2026 15:30'),
    (const Locale('pt', 'BR'), '4 de dez. de 2026 15:30'),
  ]) {
    testWidgets('formatDateTime writes the date and a 24 hour time in '
        '$locale', (tester) async {
      expect(await formatted(tester, locale, afternoon), expected);
    });
  }

  // On a host set to UTC both readings of the instant are the same text,
  // so there this cannot tell the device's zone from UTC.
  testWidgets("formatDateTime shows a UTC instant on the device's clock", (
    tester,
  ) async {
    final instant = afternoon.toUtc();

    expect(
      await formatted(tester, const Locale('en'), instant),
      'Dec 4, 2026 15:30',
    );
  });

  group('formatDuration shows the two largest units', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    const cases = {
      '45 s': Duration(seconds: 45),
      '3 min 12 s': Duration(minutes: 3, seconds: 12),
      '2 min 0 s': Duration(minutes: 2),
      '1 h 5 min': Duration(hours: 1, minutes: 5, seconds: 59),
      '0 s': Duration.zero,
    };

    for (final MapEntry(key: text, value: duration) in cases.entries) {
      test(text, () => expect(formatDuration(l10n, duration), text));
    }
  });
}
