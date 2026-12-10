import 'package:bitpocket/features/pull_requests/data/pull_request_detail_dtos.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'diff_dtos.freezed.dart';
part 'diff_dtos.g.dart';

@freezed
abstract class PathDto with _$PathDto {
  const factory({required String path}) = _PathDto;

  factory fromJson(Map<String, dynamic> json) => _$PathDtoFromJson(json);
}

/// An item of `GET .../pullrequests/{id}/diffstat`.
@freezed
abstract class DiffstatDto with _$DiffstatDto {
  const factory({
    required String status,
    @Default(0) int linesAdded,
    @Default(0) int linesRemoved,
    PathDto? old,
    @JsonKey(name: 'new') PathDto? newFile,
  }) = _DiffstatDto;

  factory fromJson(Map<String, dynamic> json) => _$DiffstatDtoFromJson(json);
}

const diffstatFields =
    'next,values.status,values.lines_added,values.lines_removed,'
    'values.old.path,values.new.path';

extension DiffstatDtoMapper on DiffstatDto {
  DiffFile toEntity() => DiffFile(
    change: switch (status) {
      'added' => FileChange.added,
      'removed' => FileChange.removed,
      'renamed' => FileChange.renamed,
      _ => FileChange.modified,
    },
    oldPath: old?.path,
    newPath: newFile?.path,
    linesAdded: linesAdded,
    linesRemoved: linesRemoved,
  );
}

@freezed
abstract class IdDto with _$IdDto {
  const factory({required int id}) = _IdDto;

  factory fromJson(Map<String, dynamic> json) => _$IdDtoFromJson(json);
}

@freezed
abstract class InlineDto with _$InlineDto {
  const factory({required String path, int? from, int? to}) = _InlineDto;

  factory fromJson(Map<String, dynamic> json) => _$InlineDtoFromJson(json);
}

@freezed
abstract class CommentLinksDto with _$CommentLinksDto {
  const factory({HrefDto? code, HrefDto? html}) = _CommentLinksDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$CommentLinksDtoFromJson(json);
}

/// An item of `GET .../pullrequests/{id}/comments`.
@freezed
abstract class CommentDto with _$CommentDto {
  const factory({
    required int id,
    required NameDto user,
    required DateTime createdOn,
    required RawContentDto content,
    @Default(false) bool deleted,
    IdDto? parent,
    InlineDto? inline,
    Map<String, dynamic>? resolution,
    CommentLinksDto? links,
  }) = _CommentDto;

  factory fromJson(Map<String, dynamic> json) => _$CommentDtoFromJson(json);
}

const commentFields =
    'next,values.id,values.parent.id,values.content.raw,'
    'values.user.display_name,values.created_on,values.deleted,'
    'values.inline.path,values.inline.from,values.inline.to,'
    'values.resolution,values.links.code.href,values.links.html.href';

/// `.../diff/{ws}/{repo}:{source}..{destination}?path=...` (Findings F5).
final _revision = RegExp(r':([0-9a-f]+)\.\.(?:[^:?]*:)?([0-9a-f]+)');

extension CommentDtoMapper on CommentDto {
  PullRequestComment toEntity() {
    final match = _revision.firstMatch(links?.code?.href ?? '');
    return PullRequestComment(
      id: id,
      parentId: parent?.id,
      author: user.displayName,
      createdOn: createdOn,
      text: content.raw,
      isDeleted: deleted,
      isResolved: resolution != null,
      inline: switch (inline) {
        final anchor? => InlineAnchor(
          path: anchor.path,
          from: anchor.from,
          to: anchor.to,
        ),
        null => null,
      },
      revision: match == null
          ? null
          : (source: match.group(1)!, destination: match.group(2)!),
      webUrl: switch (links?.html?.href) {
        final href? => Uri.tryParse(href),
        null => null,
      },
    );
  }
}
