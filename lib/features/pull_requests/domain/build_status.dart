enum BuildStatus {
  none(0),
  successful(1),
  stopped(2),
  inProgress(3),
  failed(4);

  new(this._severity);

  final int _severity;

  static BuildStatus combine(Iterable<BuildStatus> statuses) {
    var combined = none;
    for (final status in statuses) {
      if (status._severity > combined._severity) combined = status;
    }
    return combined;
  }
}

final class BuildCheck {
  const new({required this.name, required this.status, this.pipelineNumber});

  final String name;
  final BuildStatus status;
  final int? pipelineNumber;
}
