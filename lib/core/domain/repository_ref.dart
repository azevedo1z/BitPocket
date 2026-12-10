import 'package:freezed_annotation/freezed_annotation.dart';

part 'repository_ref.freezed.dart';

@freezed
abstract class RepositoryRef with _$RepositoryRef {
  const factory({required String workspace, required String slug}) =
      _RepositoryRef;

  const new _();

  factory parse(String fullName) {
    final separator = fullName.indexOf('/');
    if (separator <= 0 || separator == fullName.length - 1) {
      throw FormatException('Not a repository full name', fullName);
    }
    return RepositoryRef(
      workspace: fullName.substring(0, separator),
      slug: fullName.substring(separator + 1),
    );
  }

  static RepositoryRef? tryParse(String fullName) {
    try {
      return RepositoryRef.parse(fullName);
    } on FormatException {
      return null;
    }
  }

  String get fullName => '$workspace/$slug';
}
