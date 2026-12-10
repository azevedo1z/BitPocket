import 'dart:async';
import 'dart:math' as math;

import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/platform/link_launcher.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The pull request's changed files; each file's diff loads when expanded.
class DiffScreen extends ConsumerStatefulWidget {
  const new({required this.route, super.key});

  final PullRequestDiffRoute route;

  @override
  ConsumerState<DiffScreen> createState() => _DiffScreenState();
}

class _DiffScreenState extends ConsumerState<DiffScreen> {
  /// One instance for the screen's life, so file sections do not rebuild
  /// when the screen does.
  late final DiffActions _actions = DiffActions(
    commentOn: _commentOn,
    reply: _reply,
    toggleResolved: _toggleResolved,
    open: (url) => unawaited(ref.read(linkLauncherProvider).open(url)),
  );

  PullRequestKey get _key => (widget.route.repository, widget.route.id);

  DiffSource get _source =>
      DiffSource.pullRequest(widget.route.repository, widget.route.id);

  CommentActions get _comments =>
      ref.read(commentActionsProvider(_key).notifier);

  /// One comment action at a time: a second one would be dropped, so its
  /// composer does not open.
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
    final theme = Theme.of(context);
    final files = ref.watch(diffstatProvider(_source));
    final commentsFailed = ref.watch(
      commentThreadsProvider(_key).select((threads) => threads.hasError),
    );
    ref.listen(commentActionsProvider(_key), showFailuresOf(context));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.diffTitle(widget.route.id))),
      body: AsyncValueView(
        value: files,
        onRetry: () => ref.invalidate(diffstatProvider(_source)),
        isEmpty: (loaded) => loaded.isEmpty,
        empty: EmptyView(message: l10n.diffEmpty, icon: Icons.difference),
        data: (loaded) => CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  l10n.diffCommentTip,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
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
                key: ValueKey(file.path),
                source: _source,
                file: file,
                actions: _actions,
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

/// What the rows of a pull request's diff can do; bound to the screen once.
final class DiffActions {
  const new({
    required this.commentOn,
    required this.reply,
    required this.toggleResolved,
    required this.open,
  });

  final void Function(DiffFile file, DiffLine line) commentOn;
  final void Function(CommentThread thread) reply;
  final void Function(CommentThread thread) toggleResolved;
  final void Function(Uri url) open;
}

/// One file, as a sliver: a header that stays pinned while its diff scrolls
/// under it, and, once expanded, the diff. Only an expanded section watches
/// its diff, so a file loading or a thread changing rebuilds that section
/// alone.
///
/// With [actions] (a pull request) lines can be commented on and threads
/// are shown; without them (a commit) the diff is read-only.
class DiffFileSection extends ConsumerStatefulWidget {
  const new({
    required this.source,
    required this.file,
    this.actions,
    super.key,
  });

  final DiffSource source;
  final DiffFile file;
  final DiffActions? actions;

  @override
  ConsumerState<DiffFileSection> createState() => DiffFileSectionState();
}

class DiffFileSectionState extends ConsumerState<DiffFileSection> {
  bool _expanded = false;
  _DiffRows? _rows;
  final _HighlightCache _highlights = _HighlightCache();

  DiffFile get _file => widget.file;

  void _toggle() => setState(() {
    _expanded = !_expanded;
    if (_expanded) return;
    _rows = null;
    _highlights.clear();
  });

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
      return SliverToBoxAdapter(child: _TooLarge(widget.source));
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
        // Threads exist only where there are actions and a pull request.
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
              line.text,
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

  /// The rows are rebuilt only when the diff or the threads change, never
  /// on a plain rebuild.
  _DiffRows _rowsFor(List<DiffHunk> hunks, List<CommentThread> threads) {
    final current = _rows;
    if (current != null && current.isOf(hunks, threads)) return current;
    return _rows = _DiffRows(hunks, threads);
  }
}

/// A file's diff flattened for a lazy list: threads that match no shown
/// line first (see [placeThreads]), then each hunk's lines, each followed
/// by its threads.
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

  /// How wide the line number columns must be.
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

/// Highlighted lines, kept while the file is expanded so scrolling back
/// does not run the grammar again. Emptied when the look they were made
/// for changes (theme, text size).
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

/// The styles and sizes every row of one file shares, resolved once per
/// build of its section instead of once per row.
@immutable
final class _DiffLook {
  const new _({
    required this.code,
    required this.lineNumber,
    required this.lineNumberWidth,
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
    final code = (theme.textTheme.bodySmall ?? const TextStyle()).copyWith(
      fontFamily: 'monospace',
    );
    final widest = TextPainter(
      text: TextSpan(text: '0' * lineNumberDigits, style: code),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final lineNumberWidth = widest.width + _lineNumberGap;
    widest.dispose();
    return _DiffLook._(
      code: code,
      lineNumber: code.copyWith(color: colors.onSurfaceVariant),
      lineNumberWidth: lineNumberWidth,
      brightness: theme.brightness,
      added: _addedGreen.withValues(alpha: _tintAlpha),
      removed: colors.error.withValues(alpha: _tintAlpha),
      context: colors.surface,
      hunkBackground: colors.secondaryContainer,
      hunkText: colors.onSecondaryContainer,
    );
  }

  static const _lineNumberGap = 8.0;

  /// Keeps the first line number off the screen edge.
  static const edgeGap = 4.0;

  /// Translucent tints read in light and dark themes alike; Material has no
  /// green role, so added lines use a fixed green.
  static const _tintAlpha = 0.18;
  static const _addedGreen = Color(0xFF2EA043);

  final TextStyle code;
  final TextStyle lineNumber;
  final double lineNumberWidth;
  final Brightness brightness;
  final Color added;
  final Color removed;
  final Color context;
  final Color hunkBackground;
  final Color hunkText;

  @override
  bool operator ==(Object other) =>
      other is _DiffLook &&
      other.code == code &&
      other.lineNumberWidth == lineNumberWidth &&
      other.brightness == brightness &&
      other.removed == removed &&
      other.context == context &&
      other.hunkBackground == hunkBackground &&
      other.hunkText == hunkText;

  @override
  int get hashCode => Object.hash(
    code,
    lineNumberWidth,
    brightness,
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
        leading: Icon(expanded ? Icons.expand_less : Icons.expand_more),
        title: Text(
          file.change == FileChange.renamed
              ? l10n.renamedFile(file.oldPath ?? '', file.newPath ?? '')
              : file.path,
          style: theme.textTheme.bodyMedium?.copyWith(fontFamily: 'monospace'),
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

class _TooLarge extends ConsumerWidget {
  const new(this.source);

  final DiffSource source;

  /// Where the same diff is on bitbucket.org; null until it is known.
  Uri? _webUrl(WidgetRef ref) => switch (source) {
    PullRequestDiff(:final repository, :final id) => switch (ref
        .watch(pullRequestDetailProvider((repository, id)))
        .value
        ?.webUrl) {
      final url? => url.replace(path: '${url.path}/diff'),
      null => null,
    },
    CommitDiff(:final repository, :final hash) => Uri.https(
      'bitbucket.org',
      '/${repository.workspace}/${repository.slug}/commits/$hash',
    ),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final webUrl = _webUrl(ref);
    return ListTile(
      title: Text(l10n.fileTooLarge),
      trailing: webUrl == null
          ? null
          : TextButton(
              onPressed: () =>
                  unawaited(ref.read(linkLauncherProvider).open(webUrl)),
              child: Text(l10n.openInBrowser),
            ),
    );
  }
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

/// One line of code. Where commenting is possible, a long press comments
/// on it: a tap would fire while scrolling through a long diff.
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
        Text(marker, style: look.code),
        Expanded(child: Text.rich(code)),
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
    onOpenInBrowser: switch (thread) {
      CommentThread(
        isOutdated: true,
        root: PullRequestComment(:final webUrl?),
      ) =>
        () => actions.open(webUrl),
      _ => null,
    },
  );
}
