import 'package:bitpocket/core/auth/account.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'user_dto.freezed.dart';
part 'user_dto.g.dart';

/// `GET /2.0/user` payload, only the fields the app uses.
@freezed
abstract class UserDto with _$UserDto {
  const factory({required String uuid, required String displayName}) = _UserDto;

  factory fromJson(Map<String, dynamic> json) => _$UserDtoFromJson(json);
}

extension UserDtoMapper on UserDto {
  Account toAccount() => Account(uuid: uuid, displayName: displayName);
}
