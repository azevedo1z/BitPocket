import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/app_theme.dart';
import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/core/widgets/inline_state.dart';
import 'package:bitpocket/core/widgets/pixel_art.dart';
import 'package:bitpocket/core/widgets/section_header.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:bitpocket/features/pipelines/presentation/pipeline_widgets.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:bitpocket/features/pull_requests/presentation/status_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    ),
  );

  PixelArtwork artworkShown(WidgetTester tester) =>
      tester.widget<PixelArt>(find.byType(PixelArt)).artwork;

  Color? iconColor(WidgetTester tester) =>
      tester.widget<Icon>(find.byType(Icon)).color;

  group('pixel art', () {
    for (final artwork in PixelArtwork.values) {
      test('${artwork.name} is a rectangle of known colors', () {
        final widths = {for (final row in artwork.rows) row.length};

        expect(widths, hasLength(1));
        expect(artwork.rows.join(), matches(RegExp(r'^[blw#.]+$')));
      });
    }

    testWidgets('is hidden from screen readers', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, const PixelArt(PixelArtwork.bucket));

      expect(find.byType(PixelArt), findsOneWidget);
      expect(tester.getSemantics(find.byType(PixelArt)).label, isEmpty);
      semantics.dispose();
    });
  });

  group('state views', () {
    testWidgets('an empty state shows the bucket unless told otherwise', (
      tester,
    ) async {
      await pump(tester, const EmptyView(message: 'Nothing here'));

      expect(artworkShown(tester), PixelArtwork.bucket);
    });

    testWidgets('a connection failure shows the unreachable cloud', (
      tester,
    ) async {
      await pump(tester, ErrorView(error: const Network(), onRetry: () {}));

      expect(artworkShown(tester), PixelArtwork.offline);
    });

    testWidgets('any other failure shows the alert', (tester) async {
      await pump(tester, ErrorView(error: const NotFound(), onRetry: () {}));

      expect(artworkShown(tester), PixelArtwork.alert);
    });
  });

  group('inline error', () {
    testWidgets('names the failure and retries', (tester) async {
      var retries = 0;
      await pump(
        tester,
        InlineError(error: const Network(), onRetry: () => retries++),
      );

      await tester.tap(find.text('Retry'));

      expect(find.textContaining('connection'), findsOneWidget);
      expect(retries, 1);
    });
  });

  testWidgets('a section header is announced as a heading', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, const SectionHeader('Reviewers'));

    expect(
      tester.getSemantics(find.text('Reviewers')),
      isSemantics(label: 'Reviewers', isHeader: true),
    );
    semantics.dispose();
  });

  group('status colors', () {
    for (final (status, color) in [
      (BuildStatus.successful, StatusColors.light.success),
      (BuildStatus.failed, StatusColors.light.failure),
      (BuildStatus.inProgress, StatusColors.light.running),
      (BuildStatus.stopped, StatusColors.light.warning),
    ]) {
      testWidgets('a ${status.name} build', (tester) async {
        await pump(tester, BuildStatusIcon(status));

        expect(iconColor(tester), color);
      });
    }

    for (final (state, color) in [
      (ReviewState.approved, StatusColors.light.success),
      (ReviewState.changesRequested, StatusColors.light.warning),
    ]) {
      testWidgets('a ${state.name} review', (tester) async {
        await pump(tester, ReviewStateIcon(state));

        expect(iconColor(tester), color);
      });
    }

    for (final (status, color) in [
      (PipelineStatus.successful, StatusColors.light.success),
      (PipelineStatus.failed, StatusColors.light.failure),
      (PipelineStatus.running, StatusColors.light.running),
      (PipelineStatus.pending, StatusColors.light.running),
      (PipelineStatus.paused, StatusColors.light.warning),
      (PipelineStatus.stopped, StatusColors.light.warning),
      (PipelineStatus.notRun, StatusColors.light.neutral),
      (PipelineStatus.unknown, StatusColors.light.neutral),
    ]) {
      testWidgets('a ${status.name} pipeline', (tester) async {
        await pump(tester, PipelineStatusIcon(status));

        expect(iconColor(tester), color);
      });
    }
  });
}
