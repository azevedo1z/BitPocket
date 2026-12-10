import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'diff_source.freezed.dart';

@freezed
sealed class DiffSource with _$DiffSource {
  const factory pullRequest(PullRequestKey pullRequest) = PullRequestDiff;

  const factory commit(RepositoryRef repository, String hash) = CommitDiff;
}
