// Synthetic Pipelines payloads. Their shape follows the captured responses
// in `test/fixtures/captured/` (pipelines, pipeline, steps).

String runUuid(int number) =>
    '{aaaaaaaa-0000-4000-8000-${'$number'.padLeft(12, '0')}}';

String stepUuid(int number) =>
    '{bbbbbbbb-0000-4000-8000-${'$number'.padLeft(12, '0')}}';

Map<String, Object?> _state({String? result, bool inProgress = false}) =>
    inProgress
    ? {
        'name': 'IN_PROGRESS',
        'stage': {'name': 'RUNNING'},
      }
    : {
        'name': 'COMPLETED',
        'result': {'name': result ?? 'SUCCESSFUL'},
      };

/// A run. Its target is [branch], [tag] or [pullRequest]; none of them
/// gives a run without a target. [day] orders runs: the larger, the newer.
Map<String, Object?> runJson({
  required int number,
  String? branch,
  String? tag,
  int? pullRequest,
  String? result,
  bool inProgress = false,
  String trigger = 'PUSH',
  int? seconds,
  int day = 1,
}) => {
  'uuid': runUuid(number),
  'build_number': number,
  'created_on': '2026-12-${'$day'.padLeft(2, '0')}T12:00:00.000000000Z',
  'duration_in_seconds': ?seconds,
  'state': _state(result: result, inProgress: inProgress),
  'trigger': {'name': trigger},
  if (branch != null) 'target': {'ref_type': 'branch', 'ref_name': branch},
  if (tag != null) 'target': {'ref_type': 'tag', 'ref_name': tag},
  if (pullRequest != null)
    'target': {
      'source': 'feature/x',
      'pullrequest': {'id': pullRequest},
    },
};

Map<String, Object?> stepJson(
  int number,
  String name, {
  String? result,
  int? seconds,
}) => {
  'uuid': stepUuid(number),
  'name': name,
  'duration_in_seconds': ?seconds,
  'state': _state(result: result),
};
