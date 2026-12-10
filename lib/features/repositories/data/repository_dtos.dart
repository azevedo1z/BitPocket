import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/repositories/domain/repository.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'repository_dtos.freezed.dart';
part 'repository_dtos.g.dart';

/// An item of `GET /2.0/user/workspaces`.
@freezed
abstract class WorkspaceMembershipDto with _$WorkspaceMembershipDto {
  const factory({required WorkspaceDto workspace}) = _WorkspaceMembershipDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$WorkspaceMembershipDtoFromJson(json);
}

@freezed
abstract class WorkspaceDto with _$WorkspaceDto {
  /// The membership list gives no name (only slug, uuid and links).
  const factory({required String slug}) = _WorkspaceDto;

  factory fromJson(Map<String, dynamic> json) => _$WorkspaceDtoFromJson(json);
}

@freezed
abstract class WorkspaceNameDto with _$WorkspaceNameDto {
  const factory({String? name}) = _WorkspaceNameDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$WorkspaceNameDtoFromJson(json);
}

/// An item of `GET /2.0/repositories/{workspace}`.
@freezed
abstract class RepositoryDto with _$RepositoryDto {
  const factory({
    required String name,
    required String fullName,
    WorkspaceNameDto? workspace,
  }) = _RepositoryDto;

  factory fromJson(Map<String, dynamic> json) => _$RepositoryDtoFromJson(json);
}

extension WorkspaceDtoMapper on WorkspaceDto {
  Workspace toEntity() => Workspace(slug: slug);
}

extension RepositoryDtoMapper on RepositoryDto {
  Repository toEntity(Workspace workspace) => Repository(
    ref: RepositoryRef.parse(fullName),
    name: name,
    // The display name comes with each repository; the slug stands in.
    workspaceName: this.workspace?.name ?? workspace.slug,
  );
}

const repositoryFields =
    'next,values.name,values.full_name,values.workspace.name';
