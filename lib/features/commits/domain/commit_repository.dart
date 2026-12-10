import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/commits/domain/commit.dart';

abstract interface class CommitRepository {
  /// The newest commits of [branch], or of every branch when it is null.
  /// Given [next] (from the page before), continues that history instead.
  Future<CommitPage> commits(
    RepositoryRef repository, {
    String? branch,
    String? next,
  });

  Future<Commit> commit(RepositoryRef repository, String hash);

  /// Branches whose name contains [query] (all when empty), the most
  /// recently changed first; one page.
  Future<List<Branch>> branches(RepositoryRef repository, {String query = ''});
}
