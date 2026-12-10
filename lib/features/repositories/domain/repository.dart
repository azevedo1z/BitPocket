import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'repository.freezed.dart';

@freezed
abstract class Workspace with _$Workspace {
  const factory({required String slug}) = _Workspace;
}

@freezed
abstract class Repository with _$Repository {
  const factory({
    required RepositoryRef ref,
    required String name,
    required String workspaceName,
    Uri? avatar,
  }) = _Repository;
}

final class RepositoryCatalog {
  const new({required this.repositories, required this.failedWorkspaces});

  final List<Repository> repositories;

  final Map<String, ApiFailure> failedWorkspaces;
}
