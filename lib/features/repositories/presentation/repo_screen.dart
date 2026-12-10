import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/features/commits/presentation/branches_tab.dart';
import 'package:bitpocket/features/commits/presentation/commits_tab.dart';
import 'package:bitpocket/features/pipelines/presentation/pipeline_runs_tab.dart';
import 'package:bitpocket/features/pull_requests/presentation/open_pull_requests_tab.dart';
import 'package:material_ui/material_ui.dart';

/// A repository with its four tabs; the bottom bar stays visible (U2).
class RepoScreen extends StatefulWidget {
  const new({required this.route, super.key});

  final RepoRoute route;

  @override
  State<RepoScreen> createState() => _RepoScreenState();
}

class _RepoScreenState extends State<RepoScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: RepoTab.values.length,
    initialIndex: widget.route.tab.index,
    vsync: this,
  );

  /// The route can change under the screen: choosing a branch goes to the
  /// Commits tab of the same repository.
  @override
  void didUpdateWidget(RepoScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.route.location != widget.route.location) {
      _tabs.animateTo(widget.route.tab.index);
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repository = widget.route.repository;
    return Scaffold(
      appBar: AppBar(
        title: Text(repository.slug),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: [
            for (final tab in RepoTab.values) Tab(text: _label(l10n, tab)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          for (final tab in RepoTab.values)
            switch (tab) {
              RepoTab.pullRequests => OpenPullRequestsTab(
                repository: repository,
              ),
              RepoTab.pipelines => PipelineRunsTab(repository: repository),
              RepoTab.commits => CommitsTab(
                repository: repository,
                branch: widget.route.branch,
              ),
              RepoTab.branches => BranchesTab(repository: repository),
            },
        ],
      ),
    );
  }

  static String _label(AppLocalizations l10n, RepoTab tab) => switch (tab) {
    RepoTab.pullRequests => l10n.repoTabPullRequests,
    RepoTab.pipelines => l10n.repoTabPipelines,
    RepoTab.commits => l10n.repoTabCommits,
    RepoTab.branches => l10n.repoTabBranches,
  };
}
