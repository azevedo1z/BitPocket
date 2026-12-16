import 'package:bitpocket/core/clock.dart';
import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/app_fonts.dart';
import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:bitpocket/core/widgets/meta_line.dart';
import 'package:bitpocket/features/pull_requests/application/diff_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/presentation/code_highlighter.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_thread_card.dart';
import 'package:bitpocket/features/pull_requests/presentation/diff_line_view.dart';
import 'package:bitpocket/features/pull_requests/presentation/diff_rows.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
  DiffRows? _rows;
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

  void _followAll() => widget.allExpanded!.value ? _expand() : _collapse();

  void _toggle() => _expanded ? _collapse() : _expand();

  void _expand() {
    if (_expanded) return;
    setState(() => _expanded = true);
  }

  void _collapse() {
    if (!_expanded) return;
    setState(() {
      _expanded = false;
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
          title: Text(failureMessage(l10n, error, now: currentTime(context))),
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
      PullRequestDiff(:final pullRequest) => pullRequest,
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
    final look = DiffLook.of(context, lineNumberDigits: rows.lineNumberDigits);
    final language = CodeHighlighter.languageFor(_file.path);
    final highlighter = ref.read(codeHighlighterProvider);
    _highlights.keepFor(look.code, look.brightness);

    return SliverList.builder(
      itemCount: rows.all.length,
      itemBuilder: (context, index) => switch (rows.all[index]) {
        DiffHunkRow(:final header) => DiffHunkHeader(header, look),
        DiffThreadRow(:final thread) => _ThreadView(
          pullRequest: pullRequest!,
          thread: thread,
          actions: actions!,
        ),
        DiffLineRow(:final line) => DiffLineView(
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

  DiffRows _rowsFor(List<DiffHunk> hunks, List<CommentThread> threads) {
    final current = _rows;
    if (current != null && current.isOf(hunks, threads)) return current;
    return _rows = DiffRows(hunks, threads);
  }
}

final class _HighlightCache {
  final Map<DiffLine, TextSpan> _spans = Map.identity();
  (TextStyle, Brightness)? _style;

  void keepFor(TextStyle base, Brightness brightness) {
    final style = (base, brightness);
    if (_style == style) return;
    _spans.clear();
    _style = style;
  }

  TextSpan of(DiffLine line, TextSpan Function() highlight) =>
      _spans[line] ??= highlight();

  void clear() => _spans.clear();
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
    final status = StatusColors.of(context);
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
        subtitle: MetaLine([
          Text(_changeLabel(l10n, file.change)),
          Text('+${file.linesAdded}', style: TextStyle(color: status.success)),
          Text(
            '\u2212${file.linesRemoved}',
            style: TextStyle(color: status.failure),
          ),
        ]),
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
