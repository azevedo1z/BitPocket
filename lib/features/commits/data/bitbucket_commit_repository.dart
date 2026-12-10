import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/http/api_paths.dart';
import 'package:bitpocket/core/http/json_parsing.dart';
import 'package:bitpocket/core/http/page_iterator.dart';
import 'package:bitpocket/core/http/request_coordinator.dart';
import 'package:bitpocket/features/commits/data/commit_dtos.dart';
import 'package:bitpocket/features/commits/domain/commit.dart';
import 'package:bitpocket/features/commits/domain/commit_repository.dart';

class BitbucketCommitRepository implements CommitRepository {
  const new(this._pages, this._coordinator);

  static const _commitsPageLength = '30';
  static const _branchesPageLength = '100';

  final PageIterator _pages;
  final RequestCoordinator _coordinator;

  @override
  Future<CommitPage> commits(
    RepositoryRef repository, {
    String? branch,
    String? next,
  }) async {
    final page = next != null
        ? await _pages.page(next, CommitDto.fromJson)
        : await _pages.page(
            '${repositoryPath(repository)}/commits',
            CommitDto.fromJson,
            query: {
              'pagelen': _commitsPageLength,
              'fields': commitsFields,
              // A query parameter, so a name with a slash needs no care.
              'include': ?branch,
            },
          );
    return CommitPage([
      for (final commit in page.items) commit.toEntity(),
    ], next: page.next?.toString());
  }

  @override
  Future<Commit> commit(RepositoryRef repository, String hash) async {
    final json = await _coordinator.getJson(
      '${repositoryPath(repository)}/commit/${Uri.encodeComponent(hash)}',
      query: {'fields': commitFields},
    );
    return parseOrServerFailure(json, CommitDto.fromJson).toEntity();
  }

  @override
  Future<List<Branch>> branches(
    RepositoryRef repository, {
    String query = '',
  }) async {
    final name = query.trim();
    final page = await _pages.page(
      '${repositoryPath(repository)}/refs/branches',
      BranchDto.fromJson,
      query: {
        'pagelen': _branchesPageLength,
        'sort': '-target.date',
        'fields': branchesFields,
        if (name.isNotEmpty) 'q': 'name ~ "${_quoted(name)}"',
      },
    );
    return [for (final branch in page.items) branch.toEntity()];
  }

  /// [text] inside a double-quoted string of Bitbucket's query language.
  static String _quoted(String text) =>
      text.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
}
