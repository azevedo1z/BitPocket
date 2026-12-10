import 'package:bitpocket/core/http/http_providers.dart';
import 'package:bitpocket/features/repositories/data/bitbucket_workspace_repository.dart';
import 'package:bitpocket/features/repositories/domain/workspace_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final workspaceRepositoryProvider = Provider<WorkspaceRepository>(
  (ref) => BitbucketWorkspaceRepository(ref.watch(pageIteratorProvider)),
);
