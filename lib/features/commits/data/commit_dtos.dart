import 'package:bitpocket/features/commits/domain/commit.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'commit_dtos.freezed.dart';
part 'commit_dtos.g.dart';

@freezed
abstract class CommitUserDto with _$CommitUserDto {
  const factory({String? displayName}) = _CommitUserDto;

  factory fromJson(Map<String, dynamic> json) => _$CommitUserDtoFromJson(json);
}

/// `raw` is git's author line; `user` is there only when Bitbucket matched
/// the address to an account.
@freezed
abstract class CommitAuthorDto with _$CommitAuthorDto {
  const factory({String? raw, CommitUserDto? user}) = _CommitAuthorDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$CommitAuthorDtoFromJson(json);
}

/// A commit: an item of `GET .../commits`, `GET .../commit/{hash}`, or the
/// `target` of a branch.
@freezed
abstract class CommitDto with _$CommitDto {
  const factory({
    required String hash,
    required DateTime date,
    @Default('') String message,
    CommitAuthorDto? author,
  }) = _CommitDto;

  factory fromJson(Map<String, dynamic> json) => _$CommitDtoFromJson(json);
}

/// An item of `GET .../refs/branches`.
@freezed
abstract class BranchDto with _$BranchDto {
  const factory({required String name, required CommitDto target}) = _BranchDto;

  factory fromJson(Map<String, dynamic> json) => _$BranchDtoFromJson(json);
}

const commitFields = 'hash,date,message,author.raw,author.user.display_name';

const commitsFields =
    'next,values.hash,values.date,values.message,values.author.raw,'
    'values.author.user.display_name';

const branchesFields =
    'next,values.name,values.target.hash,values.target.date,'
    'values.target.author.raw,values.target.author.user.display_name';

extension CommitDtoMapper on CommitDto {
  Commit toEntity() => Commit(
    hash: hash,
    message: message,
    author: author?.user?.displayName ?? authorNameOf(author?.raw ?? ''),
    date: date,
  );
}

extension BranchDtoMapper on BranchDto {
  Branch toEntity() => Branch(name: name, head: target.toEntity());
}
