import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'pull_request_summary.freezed.dart';

@freezed
abstract class UserRef with _$UserRef {
  const factory({
    required String uuid,
    required String displayName,
    Uri? avatar,
  }) = _UserRef;
}

enum ReviewState { approved, changesRequested, none }

@freezed
abstract class Participant with _$Participant {
  const factory({required UserRef user, required ReviewState state}) =
      _Participant;

  const new _();

  String get userUuid => user.uuid;

  bool get hasReviewed => state != ReviewState.none;
}

extension Participants on Iterable<Participant> {
  ReviewState reviewStateOf(String userUuid) {
    for (final participant in this) {
      if (participant.userUuid == userUuid) return participant.state;
    }
    return ReviewState.none;
  }
}

@freezed
abstract class PullRequestSummary with _$PullRequestSummary {
  const factory({
    required RepositoryRef repository,
    required int id,
    required String title,
    required UserRef author,
    required DateTime updatedOn,
    @Default([]) List<Participant> participants,
  }) = _PullRequestSummary;

  const new _();

  PullRequestKey get key => (repository, id);

  bool get hasReviews =>
      participants.any((participant) => participant.hasReviewed);

  List<Participant> reviewsWith({required String? first}) => [
    for (final participant in participants)
      if (participant.hasReviewed && participant.userUuid == first) participant,
    for (final participant in participants)
      if (participant.hasReviewed && participant.userUuid != first) participant,
  ];

  PullRequestSummary withReviewState(UserRef user, ReviewState state) {
    var known = false;
    final updated = [
      for (final participant in participants)
        if (participant.userUuid == user.uuid && (known = true))
          participant.copyWith(state: state)
        else
          participant,
    ];
    return copyWith(
      participants: [
        ...updated,
        if (!known) Participant(user: user, state: state),
      ],
    );
  }
}
