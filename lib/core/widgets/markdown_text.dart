import 'dart:async';

import 'package:bitpocket/core/platform/link_launcher.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

/// Renders Markdown as Bitbucket users write it in descriptions and
/// comments: paragraphs, headings, emphasis, code, links, lists (with task
/// boxes), quotes, code blocks, rules and tables. Raw HTML shows as text.
///
/// The text is parsed once, not on every build.
class MarkdownText extends ConsumerStatefulWidget {
  const new(this.data, {super.key});

  final String data;

  @override
  ConsumerState<MarkdownText> createState() => _MarkdownTextState();
}

class _MarkdownTextState extends ConsumerState<MarkdownText> {
  late List<md.Node> _nodes = _parse(widget.data);
  final List<TapGestureRecognizer> _links = [];

  static List<md.Node> _parse(String data) => md.Document(
    extensionSet: md.ExtensionSet.gitHubFlavored,
    // Nothing here is rendered as HTML, so `<` and `&` stay as written.
    encodeHtml: false,
  ).parse(data);

  @override
  void didUpdateWidget(MarkdownText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) _nodes = _parse(widget.data);
  }

  @override
  void dispose() {
    _disposeLinks();
    super.dispose();
  }

  void _disposeLinks() {
    for (final link in _links) {
      link.dispose();
    }
    _links.clear();
  }

  TapGestureRecognizer _linkTo(Uri url) {
    final link = TapGestureRecognizer()
      ..onTap = () => unawaited(ref.read(linkLauncherProvider).open(url));
    _links.add(link);
    return link;
  }

  @override
  Widget build(BuildContext context) {
    // Every build makes new spans, so the recognizers of the last one go.
    _disposeLinks();
    final blocks = _MarkdownRenderer(Theme.of(context), _linkTo).blocks(_nodes);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: blocks,
    );
  }
}

/// Turns the Markdown tree into widgets for one build.
final class _MarkdownRenderer {
  new(this._theme, this._linkTo)
    : _body = _theme.textTheme.bodyMedium ?? const TextStyle();

  final ThemeData _theme;
  final TapGestureRecognizer Function(Uri url) _linkTo;
  final TextStyle _body;

  static const _blockGap = 8.0;
  static const _markerWidth = 24.0;
  static const _blockTags = {
    'p', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', //
    'ul', 'ol', 'blockquote', 'pre', 'hr', 'table',
  };

  ColorScheme get _colors => _theme.colorScheme;

  TextStyle get _code => _body.copyWith(
    fontFamily: 'monospace',
    backgroundColor: _colors.surfaceContainerHighest,
  );

  /// Block elements become widgets; a run of inline nodes between them (a
  /// tight list item, loose text) becomes one paragraph.
  List<Widget> blocks(List<md.Node>? nodes) {
    final widgets = <Widget>[];
    var inlineRun = <md.Node>[];
    void closeRun() {
      if (inlineRun.isEmpty) return;
      widgets.add(_paragraph(inlineRun, _body));
      inlineRun = [];
    }

    for (final node in nodes ?? const <md.Node>[]) {
      if (node is md.Element && _blockTags.contains(node.tag)) {
        closeRun();
        widgets.add(_block(node));
      } else {
        inlineRun.add(node);
      }
    }
    closeRun();
    return [
      for (final (index, widget) in widgets.indexed)
        Padding(
          padding: EdgeInsets.only(top: index == 0 ? 0 : _blockGap),
          child: widget,
        ),
    ];
  }

  Widget _block(md.Element element) {
    final text = _theme.textTheme;
    return switch (element.tag) {
      'h1' || 'h2' => _paragraph(element.children, text.titleLarge ?? _body),
      'h3' => _paragraph(element.children, text.titleMedium ?? _body),
      'h4' ||
      'h5' ||
      'h6' => _paragraph(element.children, text.titleSmall ?? _body),
      'ul' || 'ol' => _list(element),
      'blockquote' => _quote(element),
      'pre' => _codeBlock(element),
      'hr' => const Divider(),
      'table' => _table(element),
      _ => _paragraph(element.children, _body),
    };
  }

  Widget _paragraph(List<md.Node>? nodes, TextStyle style) => Text.rich(
    TextSpan(
      style: style,
      children: [
        for (final node in nodes ?? const <md.Node>[]) _inline(node, style),
      ],
    ),
  );

  /// [link] is carried down to every text of a link: a span's recognizer
  /// does not reach its children.
  InlineSpan _inline(
    md.Node node,
    TextStyle style, [
    TapGestureRecognizer? link,
  ]) {
    InlineSpan styled(md.Element element, TextStyle childStyle) => TextSpan(
      children: [
        for (final child in element.children ?? const <md.Node>[])
          _inline(child, childStyle, link),
      ],
    );

    return switch (node) {
      md.Element(tag: 'br') => const TextSpan(text: '\n'),
      md.Element(tag: 'strong') => styled(
        node,
        style.copyWith(fontWeight: FontWeight.bold),
      ),
      md.Element(tag: 'em') => styled(
        node,
        style.copyWith(fontStyle: FontStyle.italic),
      ),
      md.Element(tag: 'del') => styled(
        node,
        style.copyWith(decoration: TextDecoration.lineThrough),
      ),
      md.Element(tag: 'code') => TextSpan(
        text: node.textContent,
        style: _code,
        recognizer: link,
      ),
      md.Element(tag: 'input', :final attributes) => TextSpan(
        text: attributes.containsKey('checked') ? '☑ ' : '☐ ',
        style: style,
      ),
      md.Element(tag: 'a', :final attributes) => _link(
        node.children,
        attributes['href'],
        style,
      ),
      md.Element(tag: 'img', :final attributes) => _link(
        [md.Text(attributes['alt'] ?? attributes['src'] ?? '')],
        attributes['src'],
        style,
      ),
      md.Element() => styled(node, style),
      _ => TextSpan(text: node.textContent, style: style, recognizer: link),
    };
  }

  InlineSpan _link(List<md.Node>? label, String? target, TextStyle style) {
    final url = target == null ? null : Uri.tryParse(target);
    final link = url == null ? null : _linkTo(url);
    final linkStyle = style.copyWith(
      color: _colors.primary,
      decoration: TextDecoration.underline,
      decorationColor: _colors.primary,
    );
    return TextSpan(
      children: [
        for (final node in label ?? const <md.Node>[])
          _inline(node, linkStyle, link),
      ],
    );
  }

  Widget _list(md.Element list) {
    final first = int.tryParse(list.attributes['start'] ?? '') ?? 1;
    final items = _elementsOf(list);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, item) in items.indexed)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: _markerWidth,
                child: Text(
                  list.tag == 'ol' ? '${first + index}.' : '•',
                  style: _body,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: blocks(item.children),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _quote(md.Element quote) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(left: BorderSide(color: _colors.outline, width: 3)),
    ),
    child: Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: blocks(quote.children),
      ),
    ),
  );

  Widget _codeBlock(md.Element block) => DecoratedBox(
    decoration: BoxDecoration(
      color: _colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
    ),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(8),
      child: Text(
        block.textContent.trimRight(),
        style: _body.copyWith(fontFamily: 'monospace'),
      ),
    ),
  );

  static Iterable<md.Element> _elementsOf(md.Element parent) =>
      parent.children?.whereType<md.Element>() ?? const <md.Element>[];

  Widget _table(md.Element table) {
    final rows = [
      for (final section in _elementsOf(table)) ..._elementsOf(section),
    ];
    final columns = rows.isEmpty ? 0 : rows.first.children?.length ?? 0;
    if (columns == 0) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        border: TableBorder.all(color: _colors.outlineVariant),
        children: [
          for (final row in rows)
            TableRow(
              children: [
                for (var column = 0; column < columns; column++)
                  Padding(
                    padding: const EdgeInsets.all(6),
                    child: _cell(row.children, column),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(List<md.Node>? cells, int column) {
    if (cells == null || column >= cells.length) return const SizedBox.shrink();
    final cell = cells[column];
    final style = cell is md.Element && cell.tag == 'th'
        ? _body.copyWith(fontWeight: FontWeight.bold)
        : _body;
    return _paragraph(cell is md.Element ? cell.children : [cell], style);
  }
}
