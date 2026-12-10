import 'dart:async';

import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/storage/storage_providers.dart';
import 'package:bitpocket/features/inbox/domain/inbox.dart';
import 'package:bitpocket/features/inbox/domain/load_inbox.dart';
import 'package:bitpocket/features/pull_requests/application/pull_requests_providers.dart';
import 'package:bitpocket/features/pull_requests/data/pull_requests_data_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_change.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:bitpocket/features/repositories/application/repositories_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Inbox screen state: the selected filter and what each visited filter
/// has loaded so far.
final class InboxState {
  const new({required this.filter, required this.results});

  final InboxFilter filter;
  final Map<InboxFilter, AsyncValue<InboxSnapshot>> results;

  AsyncValue<InboxSnapshot> get current =>
      results[filter] ?? const AsyncLoading();

  /// Every loaded pull request across filters, once each.
  Iterable<PullRequestSummary> get loadedItems => {
    for (final result in results.values)
      for (final item in result.value?.items ?? const <PullRequestSummary>[])
        item.key: item,
  }.values;

  InboxState copyWith({
    InboxFilter? filter,
    Map<InboxFilter, AsyncValue<InboxSnapshot>>? results,
  }) => InboxState(
    filter: filter ?? this.filter,
    results: results ?? this.results,
  );
}

final loadInboxProvider = Provider<LoadInbox>(
  (ref) => LoadInbox(ref.watch(pullRequestRepositoryProvider)),
);

final inboxControllerProvider = NotifierProvider<InboxController, InboxState>(
  InboxController.new,
);

class InboxController extends Notifier<InboxState> {
  final Map<InboxFilter, _Load> _loads = {};

  @override
  InboxState build() {
    ref
      ..onDispose(_cancelLoads)
      ..listen(pullRequestChangesProvider, (_, change) {
        if (change != null) _apply(change);
      });
    final signedIn = ref.watch(
      sessionProvider.select((session) => session.value != null),
    );
    const initial = InboxFilter.reviewing;
    if (signedIn) unawaited(Future.microtask(() => _load(initial)));
    return const InboxState(
      filter: initial,
      results: {initial: AsyncLoading()},
    );
  }

  /// Shows [filter], loading it on its first visit (once per visit, C10).
  void select(InboxFilter filter) {
    state = state.copyWith(filter: filter);
    if (!state.results.containsKey(filter)) unawaited(_load(filter));
  }

  /// Reloads the repository list and the current filter. Over a list
  /// (pull-to-refresh) the old list stays until the new one is complete;
  /// over an error or an empty screen, results show as they arrive.
  Future<void> refresh() {
    ref
      ..invalidate(repositoriesProvider)
      ..invalidate(buildStatusProvider);
    final hasList = state.current.value?.items.isNotEmpty ?? false;
    return _load(state.filter, keepShownUntilComplete: hasList);
  }

  /// Runs again only the sources that failed, keeping the rest. A workspace
  /// that could not be listed has no sources yet, so it needs a full reload.
  Future<void> retryFailures() {
    final snapshot = state.current.value;
    if (snapshot == null ||
        snapshot.failures.isEmpty ||
        snapshot.failedWorkspaces.isNotEmpty) {
      return refresh();
    }
    // A retry replaces the running load, so it takes over what that load
    // had not finished.
    return _load(
      state.filter,
      only: [...snapshot.pending, ...snapshot.failures.keys],
      previous: snapshot,
    );
  }

  /// Records the newest item on screen as seen (D-7).
  Future<void> markSeen() =>
      ref.read(inboxLastSeenProvider.notifier).markSeen(state.loadedItems);

  /// Loads [filter]. A newer load of the same filter supersedes this one:
  /// the superseded load stops writing state and its future completes.
  Future<void> _load(
    InboxFilter filter, {
    bool keepShownUntilComplete = false,
    List<InboxSource>? only,
    InboxSnapshot? previous,
  }) async {
    _loads.remove(filter)?.cancel();
    final load = _loads[filter] = _Load();
    bool isCurrent() => identical(_loads[filter], load);

    if (!keepShownUntilComplete && previous == null) {
      _set(filter, const AsyncLoading());
    }
    final session = ref.read(sessionProvider).value;
    if (session == null) {
      load.finish();
      return;
    }
    final List<InboxSource> sources;
    final bool pinnedOnly;
    final Map<String, ApiFailure> failedWorkspaces;
    try {
      final catalog = await ref.read(repositoriesProvider.future);
      if (!isCurrent()) return;
      final plan = inboxSources(
        filter,
        repositories: [for (final r in catalog.repositories) r.ref],
        pinned: ref.read(pinnedRepositoriesProvider),
      );
      sources = only ?? plan.sources;
      pinnedOnly = plan.pinnedOnly;
      failedWorkspaces = catalog.failedWorkspaces;
    } on Object catch (error, stackTrace) {
      if (isCurrent()) {
        _set(filter, AsyncError(error, stackTrace));
        _loads.remove(filter);
        load.finish();
      }
      return;
    }

    load.listen(
      ref.read(loadInboxProvider)(
        sources,
        userUuid: session.account.uuid,
        pinnedOnly: pinnedOnly,
        failedWorkspaces: failedWorkspaces,
        previous: previous,
      ),
      onSnapshot: (snapshot) {
        if (keepShownUntilComplete && !snapshot.isComplete) return;
        _set(filter, AsyncData(load.changes.fold(snapshot, _applied)));
      },
      onDone: () {
        if (isCurrent()) _loads.remove(filter);
      },
    );
    await load.done;
  }

  /// Follows the user's own action in every loaded filter.
  void _apply(PullRequestChange change) {
    // A load still running fetched its data before the change: it must
    // reapply the change to what it reports next.
    for (final load in _loads.values) {
      load.changes.add(change);
    }
    state = state.copyWith(
      results: {
        for (final MapEntry(key: filter, value: result)
            in state.results.entries)
          filter: result.whenData((snapshot) => _applied(snapshot, change)),
      },
    );
  }

  static InboxSnapshot _applied(
    InboxSnapshot snapshot,
    PullRequestChange change,
  ) => snapshot.applying(change);

  void _set(InboxFilter filter, AsyncValue<InboxSnapshot> value) {
    state = state.copyWith(results: {...state.results, filter: value});
  }

  void _cancelLoads() {
    for (final load in _loads.values) {
      load.cancel();
    }
    _loads.clear();
  }
}

/// One run of a filter's load: its stream subscription, once started, and a
/// future that completes when the run ends or is superseded.
final class _Load {
  final Completer<void> _done = Completer();
  StreamSubscription<InboxSnapshot>? _subscription;

  /// The user's actions since this run started.
  final List<PullRequestChange> changes = [];

  Future<void> get done => _done.future;

  void listen(
    Stream<InboxSnapshot> snapshots, {
    required void Function(InboxSnapshot snapshot) onSnapshot,
    required void Function() onDone,
  }) {
    _subscription = snapshots.listen(
      onSnapshot,
      onDone: () {
        onDone();
        finish();
      },
    );
  }

  void finish() {
    if (!_done.isCompleted) _done.complete();
  }

  /// Stops the run; whoever awaits [done] is released.
  void cancel() {
    unawaited(_subscription?.cancel());
    finish();
  }
}

/// The newest `updatedOn` the user has seen in the Inbox, per account.
final inboxLastSeenProvider = NotifierProvider<InboxLastSeen, DateTime?>(
  InboxLastSeen.new,
);

class InboxLastSeen extends Notifier<DateTime?> {
  static const _preference = 'inbox.lastSeen';

  @override
  DateTime? build() {
    final uuid = ref.watch(
      sessionProvider.select((session) => session.value?.account.uuid),
    );
    if (uuid == null) return null;
    final stored = ref.read(preferencesStoreProvider).string(uuid, _preference);
    return stored == null ? null : DateTime.tryParse(stored);
  }

  Future<void> markSeen(Iterable<PullRequestSummary> onScreen) async {
    final latest = latestUpdate(onScreen);
    final current = state;
    final uuid = ref.read(sessionProvider).value?.account.uuid;
    if (uuid == null || latest == null) return;
    if (current != null && !latest.isAfter(current)) return;
    state = latest;
    await ref
        .read(preferencesStoreProvider)
        .setString(uuid, _preference, latest.toUtc().toIso8601String());
  }
}

/// Inbox items updated since the last visit (the navigation badge).
final inboxNewCountProvider = Provider<int>(
  (ref) => countNew(
    ref.watch(inboxControllerProvider).loadedItems,
    ref.watch(inboxLastSeenProvider),
  ),
);
