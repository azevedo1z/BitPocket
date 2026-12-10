import 'package:bitpocket/core/platform/link_launcher.dart';
import 'package:bitpocket/core/theme/app_fonts.dart';
import 'package:bitpocket/core/widgets/markdown_text.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

void main() {
  late RecordingLinkLauncher links;

  setUp(() => links = RecordingLinkLauncher());

  Future<void> pumpMarkdown(WidgetTester tester, String data) =>
      tester.pumpWidget(
        ProviderScope(
          overrides: [linkLauncherProvider.overrideWithValue(links)],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: MarkdownText(data)),
            ),
          ),
        ),
      );

  Finder rich(String text) => find.text(text, findRichText: true);

  TextStyle? styleOf(WidgetTester tester, String text) {
    TextStyle? found;
    for (final widget in tester.widgetList<RichText>(find.byType(RichText))) {
      widget.text.visitChildren((span) {
        if (span is TextSpan && span.text == text) found = span.style;
        return found == null;
      });
    }
    return found;
  }

  testWidgets('shows emphasis without its markers', (tester) async {
    await pumpMarkdown(tester, 'A **bold**, *slanted* and ~~gone~~ word.');

    expect(rich('A bold, slanted and gone word.'), findsOneWidget);
    expect(styleOf(tester, 'bold')?.fontWeight, FontWeight.bold);
    expect(styleOf(tester, 'slanted')?.fontStyle, FontStyle.italic);
    expect(styleOf(tester, 'gone')?.decoration, TextDecoration.lineThrough);
  });

  testWidgets('a link opens its target', (tester) async {
    await pumpMarkdown(tester, 'See [the docs](https://example.com/docs).');

    final paragraph = tester.widget<RichText>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText() == 'See the docs.',
      ),
    );
    paragraph.text.visitChildren((span) {
      if (span is TextSpan && span.text == 'the docs') {
        (span.recognizer! as TapGestureRecognizer).onTap!();
      }
      return true;
    });

    expect(links.opened, [Uri.parse('https://example.com/docs')]);
  });

  testWidgets('a link the app cannot open reads as plain text', (tester) async {
    await pumpMarkdown(tester, 'Write to [the team](mailto:team@example.com).');

    final paragraph = tester.widget<RichText>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText() == 'Write to the team.',
      ),
    );
    final recognizers = <GestureRecognizer?>[];
    paragraph.text.visitChildren((span) {
      if (span is TextSpan) recognizers.add(span.recognizer);
      return true;
    });

    expect(recognizers.nonNulls, isEmpty);
    expect(
      styleOf(tester, 'the team')?.decoration,
      isNot(TextDecoration.underline),
    );
  });

  testWidgets('a rebuild with the same text keeps what was rendered', (
    tester,
  ) async {
    await pumpMarkdown(tester, 'See [the docs](https://example.com/docs).');
    final before = tester.widget<Column>(find.byType(Column)).children;

    await pumpMarkdown(tester, 'See [the docs](https://example.com/docs).');

    expect(tester.widget<Column>(find.byType(Column)).children, same(before));
  });

  testWidgets('a theme change renders the text again', (tester) async {
    Future<void> pumpIn(ThemeData theme) => tester.pumpWidget(
      ProviderScope(
        overrides: [linkLauncherProvider.overrideWithValue(links)],
        child: MaterialApp(
          theme: theme,
          home: const Scaffold(body: MarkdownText('[docs](https://a.dev)')),
        ),
      ),
    );
    await pumpIn(ThemeData.light());
    final lightLink = styleOf(tester, 'docs')?.color;

    await pumpIn(ThemeData.dark());
    await tester.pumpAndSettle();

    expect(lightLink, ThemeData.light().colorScheme.primary);
    expect(
      styleOf(tester, 'docs')?.color,
      ThemeData.dark().colorScheme.primary,
    );
  });

  testWidgets('lists show bullets, numbers and task boxes', (tester) async {
    await pumpMarkdown(
      tester,
      '- apples\n- pears\n\n3. third\n4. fourth\n\n- [x] done\n- [ ] open',
    );

    expect(find.text('•'), findsNWidgets(4));
    expect(find.text('3.'), findsOneWidget);
    expect(find.text('4.'), findsOneWidget);
    expect(rich('apples'), findsOneWidget);
    expect(rich('☑ done'), findsOneWidget);
    expect(rich('☐ open'), findsOneWidget);
  });

  testWidgets('code keeps its text exactly, inline and in a block', (
    tester,
  ) async {
    await pumpMarkdown(
      tester,
      'Call `a < b && c` then:\n\n```dart\nfinal x = <int>[];\n```',
    );

    expect(rich('Call a < b && c then:'), findsOneWidget);
    expect(styleOf(tester, 'a < b && c')?.fontFamily, AppFonts.monoFamily);
    expect(find.text('final x = <int>[];'), findsOneWidget);
  });

  testWidgets('headings, quotes, rules and tables are laid out as blocks', (
    tester,
  ) async {
    await pumpMarkdown(
      tester,
      '# Title\n\n> quoted\n\n---\n\n| Name | Role |\n|---|---|\n| Ana | Dev |',
    );

    expect(rich('Title'), findsOneWidget);
    expect(rich('quoted'), findsOneWidget);
    expect(find.byType(Divider), findsOneWidget);
    expect(find.byType(Table), findsOneWidget);
    expect(rich('Ana'), findsOneWidget);
    expect(styleOf(tester, 'Name')?.fontWeight, FontWeight.bold);
  });

  testWidgets('plain text and raw HTML show as written', (tester) async {
    await pumpMarkdown(tester, 'Use <b>care</b> & patience');

    expect(rich('Use <b>care</b> & patience'), findsOneWidget);
  });

  testWidgets('new text replaces the old', (tester) async {
    await pumpMarkdown(tester, 'first');
    await pumpMarkdown(tester, 'second');

    expect(rich('first'), findsNothing);
    expect(rich('second'), findsOneWidget);
  });
}
