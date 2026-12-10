import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_highlight/languages/bash.dart';
import 'package:re_highlight/languages/csharp.dart';
import 'package:re_highlight/languages/css.dart';
import 'package:re_highlight/languages/dart.dart';
import 'package:re_highlight/languages/go.dart';
import 'package:re_highlight/languages/gradle.dart';
import 'package:re_highlight/languages/java.dart';
import 'package:re_highlight/languages/javascript.dart';
import 'package:re_highlight/languages/json.dart';
import 'package:re_highlight/languages/kotlin.dart';
import 'package:re_highlight/languages/markdown.dart';
import 'package:re_highlight/languages/powershell.dart';
import 'package:re_highlight/languages/python.dart';
import 'package:re_highlight/languages/scss.dart';
import 'package:re_highlight/languages/sql.dart';
import 'package:re_highlight/languages/swift.dart';
import 'package:re_highlight/languages/typescript.dart';
import 'package:re_highlight/languages/vue.dart';
import 'package:re_highlight/languages/xml.dart';
import 'package:re_highlight/languages/yaml.dart';
import 'package:re_highlight/re_highlight.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';
import 'package:re_highlight/styles/atom-one-light.dart';

/// Syntax highlighting of diff lines (S2). Only the languages BitPocket maps
/// are registered, so start-up does not parse all 200 grammars.
class CodeHighlighter {
  new() : _highlight = Highlight()..registerLanguages(_languages);

  static final Map<String, Mode> _languages = {
    'bash': langBash,
    'csharp': langCsharp,
    'css': langCss,
    'dart': langDart,
    'go': langGo,
    'gradle': langGradle,
    'java': langJava,
    'javascript': langJavascript,
    'json': langJson,
    'kotlin': langKotlin,
    'markdown': langMarkdown,
    'powershell': langPowershell,
    'python': langPython,
    'scss': langScss,
    'sql': langSql,
    'swift': langSwift,
    'typescript': langTypescript,
    'vue': langVue,
    'xml': langXml,
    'yaml': langYaml,
  };

  static const _byExtension = {
    'cs': 'csharp',
    'cshtml': 'xml',
    'razor': 'xml',
    'html': 'xml',
    'xml': 'xml',
    'csproj': 'xml',
    'ts': 'typescript',
    'tsx': 'typescript',
    'js': 'javascript',
    'mjs': 'javascript',
    'jsx': 'javascript',
    'vue': 'vue',
    'md': 'markdown',
    'json': 'json',
    'yaml': 'yaml',
    'yml': 'yaml',
    'sh': 'bash',
    'ps1': 'powershell',
    'css': 'css',
    'scss': 'scss',
    'dart': 'dart',
    'kt': 'kotlin',
    'kts': 'kotlin',
    'java': 'java',
    'py': 'python',
    'sql': 'sql',
    'gradle': 'gradle',
    'go': 'go',
    'swift': 'swift',
  };

  final Highlight _highlight;

  /// The grammar for [path] by extension, or null for plain text.
  static String? languageFor(String path) {
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    return dot < 0 ? null : _byExtension[name.substring(dot + 1).toLowerCase()];
  }

  /// One line, highlighted on its own (a diff shows fragments of a file).
  TextSpan line(
    String code,
    String? language, {
    required TextStyle base,
    required Brightness brightness,
  }) {
    if (language == null) return TextSpan(text: code, style: base);
    final renderer = TextSpanRenderer(
      base,
      brightness == Brightness.dark ? atomOneDarkTheme : atomOneLightTheme,
    );
    _highlight.highlight(code: code, language: language).render(renderer);
    return renderer.span ?? TextSpan(text: code, style: base);
  }
}

final codeHighlighterProvider = Provider<CodeHighlighter>(
  (ref) => CodeHighlighter(),
);
