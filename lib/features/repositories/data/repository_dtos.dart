import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/http/link_dtos.dart';
import 'package:bitpocket/features/repositories/domain/repository.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'repository_dtos.freezed.dart';
part 'repository_dtos.g.dart';

@freezed
abstract class WorkspaceMembershipDto with _$WorkspaceMembershipDto {
  const factory({required WorkspaceDto workspace}) = _WorkspaceMembershipDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$WorkspaceMembershipDtoFromJson(json);
}

@freezed
abstract class WorkspaceDto with _$WorkspaceDto {
  const factory({required String slug}) = _WorkspaceDto;

  factory fromJson(Map<String, dynamic> json) => _$WorkspaceDtoFromJson(json);
}

@freezed
abstract class WorkspaceNameDto with _$WorkspaceNameDto {
  const factory({String? name}) = _WorkspaceNameDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$WorkspaceNameDtoFromJson(json);
}

@freezed
abstract class RepositoryDto with _$RepositoryDto {
  const factory({
    required String name,
    required String fullName,
    WorkspaceNameDto? workspace,
    AvatarLinksDto? links,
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
    workspaceName: this.workspace?.name ?? workspace.slug,
    avatar: links?.avatarUri,
  );
}

const repositoryFields =
    'next,values.name,values.full_name,values.workspace.name,'
    'values.links.avatar.href';
