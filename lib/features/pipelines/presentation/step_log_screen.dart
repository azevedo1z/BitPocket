import 'dart:async';

import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/features/pipelines/application/pipelines_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A step's log, opened at its end, where a failure is. Earlier output is
/// loaded a chunk at a time, on request.
class StepLogScreen extends ConsumerWidget {
  const new({required this.route, super.key});

  final StepLogRoute route;

  PipelineStepKey get _key => (route.repository, route.runUuid, route.stepUuid);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.stepLogTitle)),
      body: AsyncValueView(
        value: ref.watch(stepLogProvider(_key)),
        onRetry: () => ref.invalidate(stepLogProvider(_key)),
        isEmpty: (view) => view.log.isEmpty,
        empty: EmptyView(
          message: l10n.stepLogEmpty,
          icon: Icons.article_outlined,
        ),
        data: (view) => _LogLines(
          view,
          onLoadEarlier: () =>
              unawaited(ref.read(stepLogProvider(_key).notifier).loadEarlier()),
        ),
      ),
    );
  }
}

class _LogLines extends StatelessWidget {
  const new(this.view, {required this.onLoadEarlier});

  final StepLogView view;
  final VoidCallback onLoadEarlier;

  @override
  Widget build(BuildContext context) {
    final lines = view.log.lines;
    final style = Theme.of(context).textTheme.bodySmall
        ?.copyWith(fontFamily: 'monospace');
    return SelectionArea(
      // Reversed: the list opens at the last line and builds only what is
      // on screen, however long the log is.
      child: ListView.builder(
        reverse: true,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        itemCount: lines.length + (view.log.hasEarlier ? 1 : 0),
        itemBuilder: (context, index) => index == lines.length
            ? _EarlierLines(view, onLoad: onLoadEarlier)
            : Text(lines[lines.length - 1 - index], style: style),
      ),
    );
  }
}

/// The control above the first line shown.
class _EarlierLines extends StatelessWidget {
  const new(this.view, {required this.onLoad});

  final StepLogView view;
  final VoidCallback onLoad;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (view.isLoadingEarlier) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: LinearProgressIndicator(),
      );
    }
    return Column(
      children: [
        if (view.earlierFailure case final failure?)
          Text(failureMessage(l10n, failure, now: DateTime.now())),
        TextButton(onPressed: onLoad, child: Text(l10n.stepLogLoadEarlier)),
      ],
    );
  }
}
