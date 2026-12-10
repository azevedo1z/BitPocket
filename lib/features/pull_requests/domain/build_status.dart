/// The combined state of a commit's builds (Bitbucket "statuses").
enum BuildStatus {
  none(0),
  successful(1),
  stopped(2),
  inProgress(3),
  failed(4);

  new(this._severity);

  /// What wins when builds disagree: the higher value.
  final int _severity;

  /// One status for many builds: any failure wins, then anything still
  /// running, then a stopped build; success only when all succeeded.
  static BuildStatus combine(Iterable<BuildStatus> statuses) {
    var combined = none;
    for (final status in statuses) {
      if (status._severity > combined._severity) combined = status;
    }
    return combined;
  }
}
