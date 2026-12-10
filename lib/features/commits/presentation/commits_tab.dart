import 'dart:async';

import 'package:bitpocket/core/async/settled.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/features/commits/application/commits_providers.dart';
import 'package:bitpocket/features/commits/domain/commit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The history of one branch, or of every branch when none is chosen (a
/// branch is chosen in the Branches tab). More loads as the list is
/// scrolled.
class CommitsTab extends ConsumerWidget {
  const new({required this.repository, this.branch, super.key});

  final RepositoryRef repository;
  final String? branch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = commitHistoryProvider((repository, branch));
    return Column(
      children: [
        if (branch case final name?)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: InputChip(
                label: Text(l10n.commitsOfBranch(name)),
                deleteButtonTooltipMessage: l10n.commitsShowAllBranches,
                onDeleted: () => context.go(
                  RepoRoute(repository, tab: RepoTab.commits).location,
                ),
              ),
            ),
          ),
        Expanded(
          child: AsyncValueView(
            value: ref.watch(provider),
            onRetry: () => ref.invalidate(provider),
            isEmpty: (history) => history.commits.isEmpty,
            empty: EmptyView(message: l10n.commitsEmpty, icon: Icons.commit),
            data: (history) => RefreshIndicator(
              onRefresh: () => ref.refresh(provider.future).settled,
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: history.commits.length + (history.hasMore ? 1 : 0),
                itemBuilder: (context, index) => index == history.commits.length
                    ? _MoreCommits(
                        history,
                        onLoad: () =>
                            unawaited(ref.read(provider.notifier).loadMore()),
                      )
                    : CommitTile(
                        repository: repository,
                        commit: history.commits[index],
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class CommitTile extends StatelessWidget {
  const new({required this.repository, required this.commit, super.key});

  final RepositoryRef repository;
  final Commit commit;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(commit.title, maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: Text(
      AppLocalizations.of(context).commitByline(
        commit.author,
        formatDateTime(context, commit.date),
        commit.shortHash,
      ),
    ),
    onTap: () =>
        unawaited(context.push(CommitRoute(repository, commit.hash).location)),
  );
}

/// The row after the last commit. Being built means the user reached the
/// end of what is loaded, so it asks for the next page; after a failure it
/// waits for a tap instead.
class _MoreCommits extends StatefulWidget {
  const new(this.history, {required this.onLoad});

  final CommitHistory history;
  final VoidCallback onLoad;

  @override
  State<_MoreCommits> createState() => _MoreCommitsState();
}

class _MoreCommitsState extends State<_MoreCommits> {
  @override
  void initState() {
    super.initState();
    if (widget.history.moreFailure != null) return;
    // Not during build: loading changes the state this row is built from.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onLoad();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (widget.history.moreFailure) {
      final failure? => ListTile(
        title: Text(failureMessage(l10n, failure, now: DateTime.now())),
        trailing: TextButton(onPressed: widget.onLoad, child: Text(l10n.retry)),
      ),
      null => const Padding(
        padding: EdgeInsets.all(16),
        child: LinearProgressIndicator(),
      ),
    };
  }
}
