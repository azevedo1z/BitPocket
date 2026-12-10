import 'package:bitpocket/features/repositories/domain/repository.dart';

abstract interface class WorkspaceRepository {
  Future<List<Workspace>> workspaces();

  Future<List<Repository>> repositories(Workspace workspace);
}
