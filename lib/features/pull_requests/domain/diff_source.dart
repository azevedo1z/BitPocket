import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'diff_source.freezed.dart';

/// What a diff is of: the changes of a pull request, or of one commit
/// against its first parent.
@freezed
sealed class DiffSource with _$DiffSource {
  const factory pullRequest(RepositoryRef repository, int id) = PullRequestDiff;

  const factory commit(RepositoryRef repository, String hash) = CommitDiff;
}
