import 'package:bitpocket/core/async/settled.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/features/pipelines/application/pipelines_providers.dart';
import 'package:bitpocket/features/pipelines/presentation/pipeline_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The latest runs of one repository.
class PipelineRunsTab extends ConsumerWidget {
  const new({required this.repository, super.key});

  final RepositoryRef repository;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = pipelineRunsProvider(repository);
    return AsyncValueView(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      isEmpty: (runs) => runs.isEmpty,
      empty: EmptyView(
        message: AppLocalizations.of(context).pipelinesEmpty,
        icon: Icons.play_circle_outline,
      ),
      data: (runs) => RefreshIndicator(
        onRefresh: () => ref.refresh(provider.future).settled,
        child: ListView.builder(
          // Pull-to-refresh must work even when the list fits the screen.
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: runs.length,
          itemBuilder: (context, index) => PipelineRunTile(run: runs[index]),
        ),
      ),
    );
  }
}
