import 'package:freezed_annotation/freezed_annotation.dart';

part 'link_dtos.freezed.dart';
part 'link_dtos.g.dart';

@freezed
abstract class LinkDto with _$LinkDto {
  const factory({String? href}) = _LinkDto;

  factory fromJson(Map<String, dynamic> json) => _$LinkDtoFromJson(json);
}

@freezed
abstract class AvatarLinksDto with _$AvatarLinksDto {
  const factory({LinkDto? avatar}) = _AvatarLinksDto;

  const new _();

  factory fromJson(Map<String, dynamic> json) => _$AvatarLinksDtoFromJson(json);

  Uri? get avatarUri {
    final uri = Uri.tryParse(avatar?.href ?? '');
    return uri != null && uri.isScheme('https') && uri.host.isNotEmpty
        ? uri
        : null;
  }
}
