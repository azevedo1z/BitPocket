import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_change.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'inbox.freezed.dart';

enum InboxFilter { reviewing, mine }

/// One query the Inbox runs: a repository (Reviewing) or a workspace (Mine).
@freezed
sealed class InboxSource with _$InboxSource {
  const factory reviewingIn(RepositoryRef repository) = ReviewingIn;

  const factory authoredIn(String workspace) = AuthoredIn;

  const new _();

  /// What the failure list shows for this source.
  String get label => switch (this) {
    ReviewingIn(:final repository) => repository.fullName,
    AuthoredIn(:final workspace) => workspace,
  };
}

/// The Inbox as known so far: results arrive source by source.
final class InboxSnapshot {
  const new({
    required this.items,
    required this.pending,
    required this.failures,
    required this.pinnedOnly,
    this.failedWorkspaces = const {},
  });

  /// Deduplicated by repository and id, most recently updated first.
  final List<PullRequestSummary> items;

  /// Sources still loading.
  final Set<InboxSource> pending;

  final Map<InboxSource, ApiFailure> failures;

  /// Workspaces whose repositories could not be listed, so none of their
  /// pull requests are in [items].
  final Map<String, ApiFailure> failedWorkspaces;

  /// Reviewing covers pinned repositories only (above the cap, F4).
  final bool pinnedOnly;

  bool get isComplete => pending.isEmpty;

  /// This snapshot after the user's own [change], without a reload.
  InboxSnapshot applying(PullRequestChange change) => InboxSnapshot(
    items: switch (change) {
      ReviewChanged(:final userUuid, :final state) => [
        for (final item in items)
          if (change.isAbout(item))
            item.withReviewState(userUuid, state)
          else
            item,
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

  /// What could not be loaded, for the failure notice.
  List<String> get failureLabels => [
    ...failedWorkspaces.keys,
    for (final source in failures.keys) source.label,
  ];
}

/// Above this many repositories, Reviewing covers pinned ones only, so one
/// refresh stays within the hourly budget (F4, user decision 2026-12-05).
const reviewingRepositoryCap = 50;

/// The sources a filter needs.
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

/// Items updated after [lastSeen] (server clock only, D-7). Nothing is new
/// before the first visit has been recorded.
bool isNew(PullRequestSummary item, DateTime? lastSeen) =>
    lastSeen != null && item.updatedOn.isAfter(lastSeen);

int countNew(Iterable<PullRequestSummary> items, DateTime? lastSeen) =>
    items.where((item) => isNew(item, lastSeen)).length;

/// The newest `updatedOn` among [items], or null when there are none.
DateTime? latestUpdate(Iterable<PullRequestSummary> items) {
  DateTime? latest;
  for (final item in items) {
    if (latest == null || item.updatedOn.isAfter(latest)) {
      latest = item.updatedOn;
    }
  }
  return latest;
}
