import 'dart:async';

import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/core/widgets/back_arrow.dart';
import 'package:bitpocket/core/widgets/failure_snack_bar.dart';
import 'package:bitpocket/core/widgets/notice_card.dart';
import 'package:bitpocket/features/pull_requests/application/diff_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_composer.dart';
import 'package:bitpocket/features/pull_requests/presentation/diff_file_section.dart';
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

  DiffSource get _source => DiffSource.pullRequest(_key);

  CommentActions get _comments =>
      ref.read(commentActionsProvider(_key).notifier);

  bool get _isCommenting => ref.read(commentActionsProvider(_key)).isLoading;

  void _commentOn(DiffFile file, DiffLine line) => unawaited(() async {
    if (_isCommenting) return;
    final comments = _comments;
    final anchor = anchorFor(file.path, line);
    final text = await showCommentComposer(
      context,
      title: AppLocalizations.of(context)
          .commentOnLine(file.path, (anchor.to ?? anchor.from)!),
    );
    if (text != null) await comments.add(text, inline: anchor);
  }());

  void _reply(CommentThread thread) => unawaited(() async {
    if (_isCommenting) return;
    final comments = _comments;
    final text = await showCommentComposer(
      context,
      title: AppLocalizations.of(context).replyTo(thread.root.author),
    );
    if (text != null) await comments.add(text, parentId: thread.root.id);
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
