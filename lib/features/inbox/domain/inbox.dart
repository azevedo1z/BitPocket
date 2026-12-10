import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_change.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'inbox.freezed.dart';

enum InboxFilter { reviewing, mine }

@freezed
sealed class InboxSource with _$InboxSource {
  const factory reviewingIn(RepositoryRef repository) = ReviewingIn;

  const factory authoredIn(String workspace) = AuthoredIn;

  const new _();

  String get label => switch (this) {
    ReviewingIn(:final repository) => repository.fullName,
    AuthoredIn(:final workspace) => workspace,
  };
}

final class InboxSnapshot {
  const new({
    required this.items,
    required this.pending,
    required this.failures,
    required this.pinnedOnly,
    this.failedWorkspaces = const {},
  });

  final List<PullRequestSummary> items;

  final Set<InboxSource> pending;

  final Map<InboxSource, ApiFailure> failures;

  final Map<String, ApiFailure> failedWorkspaces;

  final bool pinnedOnly;

  bool get isComplete => pending.isEmpty;

  InboxSnapshot applying(PullRequestChange change) => InboxSnapshot(
    items: switch (change) {
      ReviewChanged(:final user, :final state) => [
        for (final item in items)
          if (change.isAbout(item)) item.withReviewState(user, state) else item,
      ],
      PullRequestClosed() => [
        for (final item in items)
          if (!change.isAbout(item)) item,
      ],
    },
    pending: pending,
    failures: failures,
    pinnedOnly: pinnedOnly,
    failedWorkspaces: failedWorkspaces,
  );

  bool get hasFailures => failures.isNotEmpty || failedWorkspaces.isNotEmpty;

  List<String> get failureLabels => [
    ...failedWorkspaces.keys,
    for (final source in failures.keys) source.label,
  ];
}

const reviewingRepositoryCap = 50;

({List<InboxSource> sources, bool pinnedOnly}) inboxSources(
  InboxFilter filter, {
  required List<RepositoryRef> repositories,
  required Set<RepositoryRef> pinned,
}) {
  switch (filter) {
    case InboxFilter.reviewing:
      final pinnedOnly = repositories.length > reviewingRepositoryCap;
      final targets = pinnedOnly
          ? repositories.where(pinned.contains)
          : repositories;
      return (
        sources: [for (final repository in targets) ReviewingIn(repository)],
        pinnedOnly: pinnedOnly,
      );
    case InboxFilter.mine:
      final workspaces = {for (final r in repositories) r.workspace};
      return (
        sources: [for (final workspace in workspaces) AuthoredIn(workspace)],
        pinnedOnly: false,
      );
  }
}

bool isNew(PullRequestSummary item, DateTime? lastSeen) =>
    lastSeen != null && item.updatedOn.isAfter(lastSeen);

int countNew(Iterable<PullRequestSummary> items, DateTime? lastSeen) =>
    items.where((item) => isNew(item, lastSeen)).length;

DateTime? latestUpdate(Iterable<PullRequestSummary> items) {
  DateTime? latest;
  for (final item in items) {
    if (latest == null || item.updatedOn.isAfter(latest)) {
      latest = item.updatedOn;
    }
  }
  return latest;
}
