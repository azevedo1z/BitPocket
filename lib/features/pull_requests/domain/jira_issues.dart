import 'package:freezed_annotation/freezed_annotation.dart';

part 'jira_issues.freezed.dart';

@freezed
abstract class JiraIssue with _$JiraIssue {
  const factory(String key, Uri? url) = _JiraIssue;
}

final _key = RegExp(r'\b[A-Z][A-Z0-9]+-\d+\b');

final _browseLink = RegExp(
  r'^https://([a-z0-9-]+\.atlassian\.net)/browse/([A-Z][A-Z0-9]+-\d+)$',
);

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
