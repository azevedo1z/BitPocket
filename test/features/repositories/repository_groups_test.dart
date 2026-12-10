import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/repositories/domain/repository.dart';
import 'package:bitpocket/features/repositories/domain/repository_groups.dart';
import 'package:flutter_test/flutter_test.dart';

Repository _repo(String workspace, String slug, {String? name}) => Repository(
  ref: RepositoryRef(workspace: workspace, slug: slug),
  name: name ?? slug,
  workspaceName: workspace.toUpperCase(),
);

List<String> _names(RepositoryGroup group) => [
  for (final repository in group.repositories) repository.name,
];

void main() {
  final api = _repo('beta', 'api');
  final web = _repo('beta', 'Web');
  final app = _repo('alpha', 'app');
  final docs = _repo('alpha', 'docs');
  final all = sortedByName([web, docs, api, app]);

  test('repositories are sorted by name ignoring case', () {
    expect(
      [
        for (final repository in sortedByName([web, docs, api, app]))
          repository.name,
      ],
      ['api', 'app', 'docs', 'Web'],
    );
  });

  test('groups by workspace, workspaces and names sorted ignoring case', () {
    final groups = groupRepositories(all, pinned: {});

    expect(groups, hasLength(2));
    expect((groups[0] as WorkspaceGroup).workspaceName, 'ALPHA');
    expect(_names(groups[0]), ['app', 'docs']);
    expect(_names(groups[1]), ['api', 'Web']);
  });

  test('pinned repositories come first and only once', () {
    final groups = groupRepositories(all, pinned: {web.ref, docs.ref});

    expect(groups.first, isA<PinnedGroup>());
    expect(_names(groups.first), ['docs', 'Web']);
    expect(_names(groups[1]), ['app']);
    expect(_names(groups[2]), ['api']);
  });

  test('search matches name or slug ignoring case and drops empty groups', () {
    final named = _repo('beta', 'svc-1', name: 'Billing Service');

    final groups = groupRepositories(
      sortedByName([...all, named]),
      pinned: {},
      query: 'BILL',
    );

    expect(groups, hasLength(1));
    expect(_names(groups.single), ['Billing Service']);
    expect(_names(groupRepositories(all, pinned: {}, query: ' we ').single), [
      'Web',
    ]);
  });

  test('no repositories, or no match, gives no groups', () {
    expect(groupRepositories([], pinned: {}), isEmpty);
    expect(groupRepositories(all, pinned: {}, query: 'zzz'), isEmpty);
  });

  test('a pin of a repository that no longer exists is ignored', () {
    const gone = RepositoryRef(workspace: 'alpha', slug: 'deleted');

    expect(groupRepositories(all, pinned: {gone}).first, isA<WorkspaceGroup>());
  });

  test('RepositoryRef parses a full name and rejects malformed ones', () {
    expect(
      RepositoryRef.parse('ws/repo'),
      const RepositoryRef(workspace: 'ws', slug: 'repo'),
    );
    for (final bad in ['repo', '/repo', 'ws/']) {
      expect(() => RepositoryRef.parse(bad), throwsFormatException);
    }
  });
}
