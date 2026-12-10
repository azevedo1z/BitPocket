import 'package:bitpocket/core/clock.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final now = DateTime.utc(2026, 12, 5, 12);
  late int retries;

  setUp(() => retries = 0);

  Future<void> pumpView(WidgetTester tester, AsyncValue<List<String>> value) =>
      tester.pumpWidget(
        ProviderScope(
          overrides: [clockProvider.overrideWithValue(() => now)],
          child: MaterialApp(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: AsyncValueView<List<String>>(
                value: value,
                onRetry: () => retries++,
                isEmpty: (items) => items.isEmpty,
                empty: const EmptyView(message: 'Nothing here'),
                data: (items) => Text(items.join(',')),
              ),
            ),
          ),
        ),
      );

  testWidgets('shows a spinner while loading', (tester) async {
    await pumpView(tester, const AsyncLoading());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('shows the data', (tester) async {
    await pumpView(tester, const AsyncData(['a', 'b']));

    expect(find.text('a,b'), findsOneWidget);
  });

  testWidgets('shows the empty state for empty data', (tester) async {
    await pumpView(tester, const AsyncData([]));

    expect(find.text('Nothing here'), findsOneWidget);
  });

  testWidgets('shows the failure message and retries on tap', (tester) async {
    await pumpView(tester, const AsyncError(Network(), StackTrace.empty));

    expect(
      find.text('No connection to Bitbucket. Check your network.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });

  testWidgets('tells how long to wait when rate limited', (tester) async {
    final retryAt = now.add(const Duration(minutes: 4, seconds: 30));

    await pumpView(tester, AsyncError(RateLimited(retryAt), StackTrace.empty));

    expect(find.textContaining('Try again in 5 minutes'), findsOneWidget);
  });
}
