import 'dart:async';

import 'package:bitpocket/core/async/settled.dart';
import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/core/widgets/back_arrow.dart';
import 'package:bitpocket/core/widgets/inline_state.dart';
import 'package:bitpocket/core/widgets/meta_line.dart';
import 'package:bitpocket/core/widgets/section_header.dart';
import 'package:bitpocket/features/pipelines/application/pipelines_providers.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:bitpocket/features/pipelines/presentation/pipeline_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class PipelineRunScreen extends ConsumerWidget {
  const new({required this.route, super.key});

  final PipelineRunRoute route;

  PipelineRunKey get _key => (route.repository, route.uuid);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final run = ref.watch(pipelineRunProvider(_key));
    return Scaffold(
      appBar: AppBar(
        leading: BackArrow(parent: RepoRoute(route.repository)),
        title: Text(switch (run.value) {
          final loaded? => l10n.pipelineRunNumber(loaded.buildNumber),
          null => l10n.navPipelines,
        }),
      ),
      body: AsyncValueView(
        value: run,
        onRetry: () => ref.invalidate(pipelineRunProvider(_key)),
        data: (loaded) => RefreshIndicator(
          onRefresh: () {
            ref.invalidate(pipelineStepsProvider(_key));
            return ref.refresh(pipelineRunProvider(_key).future).settled;
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              ListTile(
                leading: PipelineStatusIcon(loaded.status),
                title: pipelineTarget(l10n, loaded.target),
                subtitle: MetaLine([
                  IdText(route.repository.fullName),
                  ...pipelineRunFacts(context, loaded),
                ]),
              ),
              SectionHeader(l10n.pipelineSteps),
              _Steps(_key),
            ],
          ),
        ),
      ),
    );
  }
}

class _Steps extends ConsumerWidget {
  const new(this.run);

  final PipelineRunKey run;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final steps = ref.watch(pipelineStepsProvider(run));
    if (steps.isLoading) return const InlineLoading();
    return switch (steps) {
      AsyncData(value: []) => ListTile(title: Text(l10n.pipelineNoSteps)),
      AsyncData(:final value) => Column(
        children: [for (final step in value) _StepTile(run: run, step: step)],
      ),
      AsyncError(:final error) => InlineError(
        error: error,
        onRetry: () => ref.invalidate(pipelineStepsProvider(run)),
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

class _StepTile extends StatelessWidget {
  const new({required this.run, required this.step});

  final PipelineRunKey run;
  final PipelineStep step;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (repository, runUuid) = run;
    return ListTile(
      leading: PipelineStatusIcon(step.status),
      title: Text(step.name),
      subtitle: switch (step.duration) {
        final duration? => Text(formatDuration(l10n, duration)),
        null => null,
      },
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => unawaited(
        context.push(StepLogRoute(repository, runUuid, step.uuid).location),
      ),
    );
  }
}
