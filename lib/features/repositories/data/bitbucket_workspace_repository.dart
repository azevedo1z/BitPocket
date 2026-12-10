import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/api_config.dart';
import 'package:bitpocket/core/http/page_iterator.dart';
import 'package:bitpocket/features/repositories/data/repository_dtos.dart';
import 'package:bitpocket/features/repositories/domain/repository.dart';
import 'package:bitpocket/features/repositories/domain/workspace_repository.dart';

class BitbucketWorkspaceRepository implements WorkspaceRepository {
  const new(this._pages);

  final PageIterator _pages;

  @override
  Future<List<Workspace>> workspaces() async {
    final memberships = await _pages.all(
      'user/workspaces',
      WorkspaceMembershipDto.fromJson,
      query: {'pagelen': ApiConfig.maxPageLength},
    );
    return [for (final m in memberships) m.workspace.toEntity()];
  }

  @override
  Future<List<Repository>> repositories(Workspace workspace) async {
    final repositories = await _pages.all(
      'repositories/${Uri.encodeComponent(workspace.slug)}',
      RepositoryDto.fromJson,
      query: {'pagelen': ApiConfig.maxPageLength, 'fields': repositoryFields},
    );
    try {
      return [for (final dto in repositories) dto.toEntity(workspace)];
    } on FormatException {
      throw const Server();
    }
  }
}
