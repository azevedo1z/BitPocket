import 'package:bitpocket/features/repositories/domain/repository.dart';

abstract interface class WorkspaceRepository {
  /// Workspaces the user belongs to.
  Future<List<Workspace>> workspaces();

  /// Every repository of [workspace] the user can see.
  Future<List<Repository>> repositories(Workspace workspace);
}
