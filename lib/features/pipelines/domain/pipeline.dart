import 'package:bitpocket/core/domain/repository_ref.dart';

/// Where a run or a step stands, from the three names the API spreads the
/// answer over (Findings F7).
enum PipelineStatus {
  pending,
  running,
  paused,
  successful,
  failed,
  stopped,
  notRun,
  unknown;

  /// [state] is `PENDING`, `IN_PROGRESS` or `COMPLETED`; a completed one
  /// has a [result], one in progress a [stage]. Names this version does not
  /// know map to [unknown] instead of failing the list.
  factory from({String? state, String? result, String? stage}) =>
      switch ((state, result, stage)) {
        ('PENDING' || 'READY', _, _) => pending,
        ('IN_PROGRESS', _, 'PAUSED' || 'HALTED') => paused,
        ('IN_PROGRESS', _, _) => running,
        ('COMPLETED', 'SUCCESSFUL', _) => successful,
        ('COMPLETED', 'FAILED' || 'ERROR', _) => failed,
        ('COMPLETED', 'STOPPED' || 'EXPIRED', _) => stopped,
        ('COMPLETED', 'NOT_RUN' || 'SKIPPED', _) => notRun,
        _ => unknown,
      };
}

enum PipelineTrigger {
  push,
  manual,
  schedule,
  other;

  factory from(String? name) => switch (name) {
    'PUSH' => push,
    'MANUAL' => manual,
    'SCHEDULE' => schedule,
    _ => other,
  };
}

/// What a run built.
sealed class PipelineTarget {
  const new();
}

final class BranchTarget extends PipelineTarget {
  const new(this.name);

  final String name;
}

final class PullRequestTarget extends PipelineTarget {
  const new(this.id, {this.sourceBranch});

  final int id;
  final String? sourceBranch;
}

/// A tag or another named ref.
final class RefTarget extends PipelineTarget {
  const new(this.name);

  final String name;
}

final class UnknownTarget extends PipelineTarget {
  const new();
}

final class PipelineRun {
  const new({
    required this.repository,
    required this.uuid,
    required this.buildNumber,
    required this.status,
    required this.trigger,
    required this.target,
    required this.createdOn,
    this.duration,
  });

  final RepositoryRef repository;
  final String uuid;
  final int buildNumber;
  final PipelineStatus status;
  final PipelineTrigger trigger;
  final PipelineTarget target;
  final DateTime createdOn;

  /// Null until the API reports one.
  final Duration? duration;
}

final class PipelineStep {
  const new({
    required this.uuid,
    required this.name,
    required this.status,
    this.duration,
  });

  final String uuid;
  final String name;
  final PipelineStatus status;
  final Duration? duration;
}

/// Runs of several repositories as one list, newest first.
List<PipelineRun> newestFirst(Iterable<List<PipelineRun>> perRepository) =>
    [for (final runs in perRepository) ...runs]
      ..sort((a, b) => b.createdOn.compareTo(a.createdOn));
