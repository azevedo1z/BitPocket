import 'package:bitpocket/features/pull_requests/domain/jira_issues.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:flutter_test/flutter_test.dart';

final Uri _link = Uri.parse('https://example.atlassian.net/browse/APP-12');

void main() {
  group('jiraIssues', () {
    test('finds no key in plain text', () {
      expect(
        jiraIssues(['Fix the build', 'feature/cleanup'], const []),
        isEmpty,
      );
    });

    test('finds distinct keys in title, branch and description, in order', () {
      final issues = jiraIssues([
        'APP-12 Fix login',
        'feature/APP-12-OPS-3',
        'Also relates to OPS-3 and WEB-100.',
      ], const []);

      expect([for (final i in issues) i.key], ['APP-12', 'OPS-3', 'WEB-100']);
    });

    test('ignores lowercase and partial keys', () {
      expect(jiraIssues(['app-12, A-1, APP12, XAPP-1x'], const []), isEmpty);
    });

    test("uses Bitbucket's link for a key, and its site for other keys", () {
      final issues = jiraIssues(['APP-12', 'feature/OPS-3'], [_link]);

      expect(issues, [
        JiraIssue('APP-12', _link),
        JiraIssue(
          'OPS-3',
          Uri.parse('https://example.atlassian.net/browse/OPS-3'),
        ),
      ]);
    });

    test('a link to a host outside Atlassian is never used, even when it '
        'looks like a Jira link', () {
      final forged = Uri.parse('https://attacker.example/browse/APP-12');

      expect(jiraIssues(['APP-12', 'feature/OPS-3'], [forged]), [
        const JiraIssue('APP-12', null),
        const JiraIssue('OPS-3', null),
      ]);
    });

    test('a key has no URL when the pull request links no Jira site', () {
      expect(jiraIssues(['APP-12'], [Uri.parse('https://example.com/docs')]), [
        const JiraIssue('APP-12', null),
      ]);
    });
  });

  group('MergeOptions.preselected', () {
    test('is the default when allowed', () {
      const options = MergeOptions(
        allowed: [MergeStrategy.mergeCommit, MergeStrategy.squash],
        defaultStrategy: MergeStrategy.squash,
      );

      expect(options.preselected, MergeStrategy.squash);
    });

    test('falls back to the first allowed strategy, or none', () {
      expect(
        const MergeOptions(
          allowed: [MergeStrategy.squash],
          defaultStrategy: MergeStrategy.mergeCommit,
        ).preselected,
        MergeStrategy.squash,
      );
      expect(
        const MergeOptions(allowed: [], defaultStrategy: null).preselected,
        isNull,
      );
    });
  });
}
