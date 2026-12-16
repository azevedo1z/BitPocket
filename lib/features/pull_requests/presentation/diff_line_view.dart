import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/app_fonts.dart';
import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:material_ui/material_ui.dart';

final class DiffLook {
  const new _({
    required this.code,
    required this.lineNumber,
    required this.lineNumberWidth,
    required this.characterWidth,
    required this.strut,
    required this.brightness,
    required this.added,
    required this.removed,
    required this.context,
    required this.hunkBackground,
    required this.hunkText,
  });

  factory of(BuildContext context, {required int lineNumberDigits}) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final code = (theme.textTheme.bodySmall ?? const TextStyle()).merge(
      AppFonts.code,
    );
    final widest = TextPainter(
      text: TextSpan(text: '0' * lineNumberDigits, style: code),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final lineNumberWidth = widest.width + _lineNumberGap;
    final characterWidth = widest.width / lineNumberDigits;
    widest.dispose();
    final status = StatusColors.of(context);
    return DiffLook._(
      code: code,
      lineNumber: code.copyWith(color: colors.onSurfaceVariant),
      lineNumberWidth: lineNumberWidth,
      characterWidth: characterWidth,
      strut: StrutStyle.fromTextStyle(code, forceStrutHeight: true),
      brightness: theme.brightness,
      added: status.success.withValues(alpha: _tintAlpha),
      removed: status.failure.withValues(alpha: _tintAlpha),
      context: colors.surface,
      hunkBackground: colors.secondaryContainer,
      hunkText: colors.onSecondaryContainer,
    );
  }

  static const _lineNumberGap = 8.0;

  static const edgeGap = 4.0;

  static const _tintAlpha = 0.18;
  static const _tabColumns = 4;
  static const _maxIndentColumns = 16;

  final TextStyle code;
  final TextStyle lineNumber;
  final double lineNumberWidth;
  final double characterWidth;
  final StrutStyle strut;
  final Brightness brightness;
  final Color added;
  final Color removed;
  final Color context;
  final Color hunkBackground;
  final Color hunkText;

  double indentOf(String text) {
    var columns = 0;
    for (final unit in text.codeUnits) {
      if (unit == 0x20) {
        columns++;
      } else if (unit == 0x09) {
        columns += _tabColumns;
      } else {
        break;
      }
    }
    return characterWidth *
        (columns > _maxIndentColumns ? _maxIndentColumns : columns);
  }
}

class DiffHunkHeader extends StatelessWidget {
  const new(this.header, this.look, {super.key});

  final String header;
  final DiffLook look;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: look.hunkBackground,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(header, style: look.code.copyWith(color: look.hunkText)),
    ),
  );
}

class DiffLineView extends StatelessWidget {
  const new({
    required this.line,
    required this.look,
    required this.code,
    required this.onComment,
    super.key,
  });

  final DiffLine line;
  final DiffLook look;
  final TextSpan code;
  final VoidCallback? onComment;

  @override
  Widget build(BuildContext context) {
    final (background, marker) = switch (line.kind) {
      DiffLineKind.added => (look.added, '+'),
      DiffLineKind.removed => (look.removed, '-'),
      DiffLineKind.context => (look.context, ' '),
    };
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(width: DiffLook.edgeGap),
        _lineNumber(line.oldLine),
        _lineNumber(line.newLine),
        Text(marker, style: look.code, strutStyle: look.strut),
        SizedBox(width: look.indentOf(line.text)),
        Expanded(child: Text.rich(code, strutStyle: look.strut)),
      ],
    );
    final comment = onComment;
    if (comment == null) return ColoredBox(color: background, child: row);
    return Semantics(
      onLongPress: comment,
      onLongPressHint: AppLocalizations.of(context).commentOnLineAction,
      child: Material(
        color: background,
        child: InkWell(
          onLongPress: comment,
          excludeFromSemantics: true,
          child: row,
        ),
      ),
    );
  }

  Widget _lineNumber(int? number) => SizedBox(
    width: look.lineNumberWidth,
    child: Text(
      '${number ?? ''}',
      style: look.lineNumber,
      strutStyle: look.strut,
      maxLines: 1,
      softWrap: false,
    ),
  );
}
