import 'package:bitpocket/core/auth/account.dart';
import 'package:bitpocket/core/http/link_dtos.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'user_dto.freezed.dart';
part 'user_dto.g.dart';

@freezed
abstract class UserDto with _$UserDto {
  const factory({required String uuid, required String displayName}) = _UserDto;

  factory fromJson(Map<String, dynamic> json) => _$UserDtoFromJson(json);
}

@freezed
abstract class UserAvatarDto with _$UserAvatarDto {
  const factory({AvatarLinksDto? links}) = _UserAvatarDto;

  factory fromJson(Map<String, dynamic> json) => _$UserAvatarDtoFromJson(json);
}

const userAvatarFields = 'links.avatar.href';

extension UserDtoMapper on UserDto {
  Account toAccount() => Account(uuid: uuid, displayName: displayName);
}
