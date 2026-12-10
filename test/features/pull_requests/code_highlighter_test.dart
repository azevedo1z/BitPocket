import 'package:bitpocket/features/pull_requests/presentation/code_highlighter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _base = TextStyle(fontSize: 12);

/// The spans that carry text, in reading order.
List<TextSpan> _textSpansOf(TextSpan line) {
  final spans = <TextSpan>[];
  line.visitChildren((span) {
    if (span is TextSpan && span.text != null) spans.add(span);
    return true;
  });
  return spans;
}

void main() {
  group('languageFor', () {
    for (final (path, language) in [
      ('lib/app.dart', 'dart'),
      ('src/Program.cs', 'csharp'),
      ('src/App.tsx', 'typescript'),
      ('pipelines/build.yml', 'yaml'),
      ('build.gradle.kts', 'kotlin'),
      ('web/INDEX.HTML', 'xml'),
      ('notes.txt', null),
      ('LICENSE', null),
      ('v1.2/Makefile', null),
    ]) {
      test('"$path" is highlighted as $language', () {
        expect(CodeHighlighter.languageFor(path), language);
      });
    }
  });

  group('line', () {
    final highlighter = CodeHighlighter();

    test('a line of a known language is split into styled spans that keep '
        'its text', () {
      const code = "final name = 'BitPocket'; // app";

      final spans = _textSpansOf(
        highlighter.line(
          code,
          'dart',
          base: _base,
          brightness: Brightness.light,
        ),
      );

      expect(spans.length, greaterThan(1));
      expect(spans.map((span) => span.text).join(), code);
      expect(
        {for (final span in spans) span.style?.color}.length,
        greaterThan(1),
      );
    });

    test('a file of an unknown type is shown as plain text', () {
      const code = "final name = 'BitPocket'; // app";

      final line = highlighter.line(
        code,
        CodeHighlighter.languageFor('notes.txt'),
        base: _base,
        brightness: Brightness.light,
      );

      expect(line.text, code);
      expect(line.children, isNull);
      expect(line.style, _base);
    });
  });
}
