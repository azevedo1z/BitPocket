import 'package:freezed_annotation/freezed_annotation.dart';

part 'jira_issues.freezed.dart';

/// A Jira issue key found in a pull request, with its URL when known
/// ([url] is null when the pull request gives no way to know the site).
@freezed
abstract class JiraIssue with _$JiraIssue {
  const factory(String key, Uri? url) = _JiraIssue;
}

/// The Jira key pattern of DD13; lowercase keys are not keys.
final _key = RegExp(r'\b[A-Z][A-Z0-9]+-\d+\b');

/// A Jira Cloud issue link. The host is restricted because pull request
/// authors control the description's links.
final _browseLink = RegExp(
  r'^https://([a-z0-9-]+\.atlassian\.net)/browse/([A-Z][A-Z0-9]+-\d+)$',
);

/// Distinct keys in [texts] (title, branch, description), in order of first
/// appearance. URLs come from Bitbucket's own links to Jira ([links], from
/// the rendered HTML); a key without a link uses the site of another link.
List<JiraIssue> jiraIssues(Iterable<String> texts, Iterable<Uri> links) {
  final linked = <String, Uri>{};
  String? site;
  for (final link in links) {
    final match = _browseLink.firstMatch(link.toString());
    if (match == null) continue;
    site ??= match.group(1);
    linked.putIfAbsent(match.group(2)!, () => link);
  }
  final keys = <String>{
    for (final text in texts)
      for (final match in _key.allMatches(text)) match.group(0)!,
  };
  return [
    for (final key in keys)
      JiraIssue(
        key,
        linked[key] ?? (site == null ? null : Uri.https(site, '/browse/$key')),
      ),
  ];
}
