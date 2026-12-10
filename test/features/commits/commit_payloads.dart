// Synthetic commit and branch payloads. Their shape follows the captured
// responses in `test/fixtures/captured/` (commits, commit, branches).

String commitHash(int number) => '$number'.padLeft(40, 'a');

/// A commit made on day [day] of December 2026. With [account], Bitbucket
/// matched the author to a user; without it only git's author line exists.
Map<String, Object?> commitJson(
  int number, {
  String message = 'Fix the thing',
  String author = 'Ana Author',
  bool account = true,
  int day = 1,
}) => {
  'hash': commitHash(number),
  'date': '2026-12-${'$day'.padLeft(2, '0')}T10:00:00+00:00',
  'message': message,
  'author': {
    'raw': '$author <author@example.com>',
    if (account) 'user': {'display_name': author},
  },
};

Map<String, Object?> branchJson(String name, {int head = 1}) => {
  'name': name,
  'target': commitJson(head)..remove('message'),
};
