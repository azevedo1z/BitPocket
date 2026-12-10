import 'package:bitpocket/core/http/http_providers.dart';
import 'package:bitpocket/features/commits/data/bitbucket_commit_repository.dart';
import 'package:bitpocket/features/commits/domain/commit_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final commitRepositoryProvider = Provider<CommitRepository>(
  (ref) => BitbucketCommitRepository(
    ref.watch(pageIteratorProvider),
    ref.watch(requestCoordinatorProvider),
  ),
);
