import 'package:bitpocket/core/async/settled.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/core/widgets/notice_card.dart';
import 'package:bitpocket/features/pipelines/application/pipelines_providers.dart';
import 'package:bitpocket/features/pipelines/presentation/pipeline_widgets.dart';
import 'package:bitpocket/features/repositories/application/repositories_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Runs of the pinned repositories, newest first. Pins bound what this
/// destination costs (D3); every repository's runs are in its own screen.
class PipelinesScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final pipelines = ref.watch(pinnedPipelinesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navPipelines)),
      body: pipelines.hasPins
          ? _PinnedRuns(pipelines)
          : EmptyView(
              message: l10n.pipelinesNoPins,
              icon: Icons.push_pin_outlined,
            ),
    );
  }
}

class _PinnedRuns extends ConsumerWidget {
  const new(this.pipelines);

  final PinnedPipelines pipelines;

  Future<void> _reload(WidgetRef ref, Iterable<RepositoryRef> repositories) =>
      Future.wait([
        for (final repository in repositories)
          ref.refresh(pipelineRunsProvider(repository).future).settled,
      ]);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final failed = pipelines.failures.keys;
    final nothingToShow =
        pipelines.runs.isEmpty && failed.isEmpty && !pipelines.isLoading;
    final header = [
      if (pipelines.isLoading) const LinearProgressIndicator(),
      if (failed.isNotEmpty)
        NoticeCard(
          l10n.loadFailures(
            [for (final repository in failed) repository.fullName].join(', '),
          ),
          action: TextButton(
            onPressed: () => _reload(ref, failed.toList()),
            child: Text(l10n.retry),
          ),
        ),
      if (nothingToShow)
        Padding(
          padding: const EdgeInsets.all(32),
          child: Text(l10n.pipelinesEmpty, textAlign: TextAlign.center),
        ),
    ];
    return RefreshIndicator(
      onRefresh: () => _reload(ref, ref.read(pinnedRepositoriesProvider)),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: header.length + pipelines.runs.length,
        itemBuilder: (context, index) => index < header.length
            ? header[index]
            : PipelineRunTile(
                run: pipelines.runs[index - header.length],
                showRepository: true,
              ),
      ),
    );
  }
}
