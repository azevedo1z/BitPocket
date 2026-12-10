import 'dart:async';
import 'dart:math' as math;

import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/theme/app_fonts.dart';
import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/core/widgets/back_arrow.dart';
import 'package:bitpocket/core/widgets/failure_snack_bar.dart';
import 'package:bitpocket/core/widgets/notice_card.dart';
import 'package:bitpocket/features/pull_requests/application/diff_providers.dart';
import 'package:bitpocket/features/pull_requests/application/pull_request_detail_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:bitpocket/features/pull_requests/presentation/code_highlighter.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_composer.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_thread_card.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class DiffScreen extends ConsumerStatefulWidget {
  const new({required this.route, super.key});

  final PullRequestDiffRoute route;

  @override
  ConsumerState<DiffScreen> createState() => _DiffScreenState();
}

class _DiffScreenState extends ConsumerState<DiffScreen> {
  late final DiffActions _actions = DiffActions(
    commentOn: _commentOn,
    reply: _reply,
    toggleResolved: _toggleResolved,
  );

  final _scroll = ScrollController();
  final ValueNotifier<bool> _allExpanded = ValueNotifier(false);
  final _sections = <String, GlobalKey>{};

  @override
  void dispose() {
    _scroll.dispose();
    _allExpanded.dispose();
    super.dispose();
  }

  GlobalKey _sectionKey(String path) =>
      _sections.putIfAbsent(path, GlobalKey.new);

  double? _startOf(DiffFile file) {
    final sliver = _sections[file.path]?.currentContext?.findRenderObject();
    return sliver is RenderSliver
        ? sliver.constraints.precedingScrollExtent
        : null;
  }

  void _nextFile(List<DiffFile> files) {
    const tolerance = 1.0;
    final from = _scroll.offset + tolerance;
    for (final file in files) {
      final start = _startOf(file);
      if (start == null || start <= from) continue;
      _scroll.jumpTo(start.clamp(0, _scroll.position.maxScrollExtent));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final settled = _startOf(file);
        if (!mounted || settled == null) return;
        _scroll.jumpTo(settled.clamp(0, _scroll.position.maxScrollExtent));
      });
      return;
    }
  }

  PullRequestKey get _key => (widget.route.repository, widget.route.id);

  DiffSource get _source =>
      DiffSource.pullRequest(widget.route.repository, widget.route.id);

  CommentActions get _comments =>
      ref.read(commentActionsProvider(_key).notifier);

  bool get _isCommenting => ref.read(commentActionsProvider(_key)).isLoading;

  void _commentOn(DiffFile file, DiffLine line) => unawaited(() async {
    if (_isCommenting) return;
    final anchor = anchorFor(file.path, line);
    final text = await showCommentComposer(
      context,
      title: AppLocalizations.of(context)
          .commentOnLine(file.path, (anchor.to ?? anchor.from)!),
    );
    if (text != null) await _comments.add(text, inline: anchor);
  }());

  void _reply(CommentThread thread) => unawaited(() async {
    if (_isCommenting) return;
    final text = await showCommentComposer(
      context,
      title: AppLocalizations.of(context).replyTo(thread.root.author),
    );
    if (text != null) await _comments.add(text, parentId: thread.root.id);
  }());

  void _toggleResolved(CommentThread thread) => unawaited(
    thread.root.isResolved
        ? _comments.unresolve(thread)
        : _comments.resolve(thread),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final files = ref.watch(diffstatProvider(_source));
    final commentsFailed = ref.watch(
      commentThreadsProvider(_key).select((threads) => threads.hasError),
    );
    ref.listen(commentActionsProvider(_key), showFailuresOf(context));

    return Scaffold(
      appBar: AppBar(
        leading: BackArrow(
          parent: PullRequestRoute(widget.route.repository, widget.route.id),
        ),
        title: Text(l10n.diffTitle(widget.route.id)),
        actions: [
          ValueListenableBuilder(
            valueListenable: _allExpanded,
            builder: (context, expanded, _) => IconButton(
              tooltip: expanded ? l10n.diffCollapseAll : l10n.diffExpandAll,
              icon: Icon(
                expanded
                    ? Icons.unfold_less_rounded
                    : Icons.unfold_more_rounded,
              ),
              onPressed: () => _allExpanded.value = !expanded,
            ),
          ),
        ],
      ),
      floatingActionButton: switch (files.value) {
        final loaded? when loaded.length > 1 => FloatingActionButton.small(
          tooltip: l10n.diffNextFile,
          onPressed: () => _nextFile(loaded),
          child: const Icon(Icons.arrow_downward_rounded),
        ),
        _ => null,
      },
      body: AsyncValueView(
        value: files,
        onRetry: () => ref.invalidate(diffstatProvider(_source)),
        isEmpty: (loaded) => loaded.isEmpty,
        empty: EmptyView(message: l10n.diffEmpty),
        data: (loaded) => CustomScrollView(
          controller: _scroll,
          slivers: [
            if (commentsFailed)
              SliverToBoxAdapter(
                child: NoticeCard(
                  l10n.commentsLoadFailed,
                  action: TextButton(
                    onPressed: () =>
                        ref.invalidate(commentThreadsProvider(_key)),
                    child: Text(l10n.retry),
                  ),
                ),
              ),
            for (final file in loaded)
              DiffFileSection(
                key: _sectionKey(file.path),
                source: _source,
                file: file,
                actions: _actions,
                allExpanded: _allExpanded,
              ),
            SliverPadding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class DiffActions {
  const new({
    required this.commentOn,
    required this.reply,
    required this.toggleResolved,
  });

  final void Function(DiffFile file, DiffLine line) commentOn;
  final void Function(CommentThread thread) reply;
  final void Function(CommentThread thread) toggleResolved;
}

class DiffFileSection extends ConsumerStatefulWidget {
  const new({
    required this.source,
    required this.file,
    this.actions,
    this.allExpanded,
    super.key,
  });

  final DiffSource source;
  final DiffFile file;
  final DiffActions? actions;
  final ValueListenable<bool>? allExpanded;

  @override
  ConsumerState<DiffFileSection> createState() => DiffFileSectionState();
}

class DiffFileSectionState extends ConsumerState<DiffFileSection> {
  bool _expanded = false;
  _DiffRows? _rows;
  final _HighlightCache _highlights = _HighlightCache();

  DiffFile get _file => widget.file;

  @override
  void initState() {
    super.initState();
    widget.allExpanded?.addListener(_followAll);
  }

  @override
  void dispose() {
    widget.allExpanded?.removeListener(_followAll);
    super.dispose();
  }

  void _followAll() => _expand(expanded: widget.allExpanded!.value);

  void _toggle() => _expand(expanded: !_expanded);

  void _expand({required bool expanded}) {
    if (expanded == _expanded) return;
    setState(() {
      _expanded = expanded;
      if (expanded) return;
      _rows = null;
      _highlights.clear();
    });
  }

  @override
  Widget build(BuildContext context) => SliverMainAxisGroup(
    slivers: [
      PinnedHeaderSliver(
        child: _FileHeader(_file, expanded: _expanded, onTap: _toggle),
      ),
      if (_expanded) _body(context),
    ],
  );

  Widget _body(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_file.isTooLarge) {
      return const SliverToBoxAdapter(child: _TooLarge());
    }
    final diff = fileDiffProvider((widget.source, _file.path));
    return switch (ref.watch(diff)) {
      AsyncData(value: BinaryDiff()) => SliverToBoxAdapter(
        child: ListTile(title: Text(l10n.binaryFile)),
      ),
      AsyncData(value: TextDiff(:final hunks)) => _lines(context, hunks),
      AsyncError(:final error) => SliverToBoxAdapter(
        child: ListTile(
          title: Text(failureMessage(l10n, error, now: DateTime.now())),
          trailing: TextButton(
            onPressed: () => ref.invalidate(diff),
            child: Text(l10n.retry),
          ),
        ),
      ),
      _ => const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: LinearProgressIndicator(),
        ),
      ),
    };
  }

  Widget _lines(BuildContext context, List<DiffHunk> hunks) {
    final actions = widget.actions;
    final pullRequest = switch (widget.source) {
      PullRequestDiff(:final repository, :final id) => (repository, id),
      CommitDiff() => null,
    };
    final threads = pullRequest == null || actions == null
        ? const <CommentThread>[]
        : ref.watch(
                inlineThreadsProvider(pullRequest)
                    .select((byPath) => byPath[_file.path]),
              ) ??
              const <CommentThread>[];
    final rows = _rowsFor(hunks, threads);
    final look = _DiffLook.of(context, lineNumberDigits: rows.lineNumberDigits);
    final language = CodeHighlighter.languageFor(_file.path);
    final highlighter = ref.read(codeHighlighterProvider);
    _highlights.keepFor(look);

    return SliverList.builder(
      itemCount: rows.all.length,
      itemBuilder: (context, index) => switch (rows.all[index]) {
        _HunkRow(:final header) => _HunkHeader(header, look),
        _ThreadRow(:final thread) => _ThreadView(
          pullRequest: pullRequest!,
          thread: thread,
          actions: actions!,
        ),
        _LineRow(:final line) => _DiffLineView(
          line: line,
          look: look,
          code: _highlights.of(
            line,
            () => highlighter.line(
              line.text.trimLeft(),
              language,
              base: look.code,
              brightness: look.brightness,
            ),
          ),
          onComment: actions == null
              ? null
              : () => actions.commentOn(_file, line),
        ),
      },
    );
  }

  _DiffRows _rowsFor(List<DiffHunk> hunks, List<CommentThread> threads) {
    final current = _rows;
    if (current != null && current.isOf(hunks, threads)) return current;
    return _rows = _DiffRows(hunks, threads);
  }
}

final class _DiffRows {
  new(this._hunks, this._threads) {
    final placement = placeThreads(_threads, _hunks);
    var highestLine = 0;
    all = [
      for (final thread in placement.unplaced) _ThreadRow(thread),
      for (final hunk in _hunks) ...[
        _HunkRow(hunk.header),
        for (final line in hunk.lines) ...[
          _LineRow(line),
          for (final thread
              in placement.byLine[line] ?? const <CommentThread>[])
            _ThreadRow(thread),
        ],
      ],
    ];
    for (final hunk in _hunks) {
      for (final line in hunk.lines) {
        highestLine = math.max(
          highestLine,
          math.max(line.oldLine ?? 0, line.newLine ?? 0),
        );
      }
    }
    lineNumberDigits = '$highestLine'.length;
  }

  final List<DiffHunk> _hunks;
  final List<CommentThread> _threads;

  late final List<_Row> all;

  late final int lineNumberDigits;

  bool isOf(List<DiffHunk> hunks, List<CommentThread> threads) =>
      identical(hunks, _hunks) && identical(threads, _threads);
}

sealed class _Row {
  const new();
}

final class _HunkRow extends _Row {
  const new(this.header);

  final String header;
}

final class _LineRow extends _Row {
  const new(this.line);

  final DiffLine line;
}

final class _ThreadRow extends _Row {
  const new(this.thread);

  final CommentThread thread;
}

final class _HighlightCache {
  final Map<DiffLine, TextSpan> _spans = Map.identity();
  _DiffLook? _look;

  void keepFor(_DiffLook look) {
    if (_look == look) return;
    _spans.clear();
    _look = look;
  }

  TextSpan of(DiffLine line, TextSpan Function() highlight) =>
      _spans[line] ??= highlight();

  void clear() => _spans.clear();
}

@immutable
final class _DiffLook {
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
    return _DiffLook._(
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

  @override
  bool operator ==(Object other) =>
      other is _DiffLook &&
      other.code == code &&
      other.lineNumberWidth == lineNumberWidth &&
      other.brightness == brightness &&
      other.added == added &&
      other.removed == removed &&
      other.context == context &&
      other.hunkBackground == hunkBackground &&
      other.hunkText == hunkText;

  @override
  int get hashCode => Object.hash(
    code,
    lineNumberWidth,
    brightness,
    added,
    removed,
    context,
    hunkBackground,
    hunkText,
  );
}

class _FileHeader extends StatelessWidget {
  const new(this.file, {required this.expanded, required this.onTap});

  final DiffFile file;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: ListTile(
        onTap: onTap,
        leading: Icon(
          expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
        ),
        title: Text(
          file.change == FileChange.renamed
              ? l10n.renamedFile(file.oldPath ?? '', file.newPath ?? '')
              : file.path,
          style: theme.textTheme.bodyMedium?.merge(AppFonts.code),
        ),
        subtitle: Text(
          l10n.fileSummary(
            _changeLabel(l10n, file.change),
            file.linesAdded,
            file.linesRemoved,
          ),
        ),
      ),
    );
  }

  static String _changeLabel(AppLocalizations l10n, FileChange change) =>
      switch (change) {
        FileChange.added => l10n.fileAdded,
        FileChange.modified => l10n.fileModified,
        FileChange.removed => l10n.fileRemoved,
        FileChange.renamed => l10n.fileRenamed,
      };
}

class _TooLarge extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) =>
      ListTile(title: Text(AppLocalizations.of(context).fileTooLarge));
}

class _HunkHeader extends StatelessWidget {
  const new(this.header, this.look);

  final String header;
  final _DiffLook look;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: look.hunkBackground,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(header, style: look.code.copyWith(color: look.hunkText)),
    ),
  );
}

class _DiffLineView extends StatelessWidget {
  const new({
    required this.line,
    required this.look,
    required this.code,
    required this.onComment,
  });

  final DiffLine line;
  final _DiffLook look;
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
        const SizedBox(width: _DiffLook.edgeGap),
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

class _ThreadView extends ConsumerWidget {
  const new({
    required this.pullRequest,
    required this.thread,
    required this.actions,
  });

  final PullRequestKey pullRequest;
  final CommentThread thread;
  final DiffActions actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CommentThreadCard(
    thread: thread,
    busy: ref.watch(
      commentActionsProvider(pullRequest).select((action) => action.isLoading),
    ),
    onReply: () => actions.reply(thread),
    onToggleResolved: () => actions.toggleResolved(thread),
  );
}
