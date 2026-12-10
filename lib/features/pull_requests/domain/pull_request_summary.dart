import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'pull_request_summary.freezed.dart';

@freezed
abstract class UserRef with _$UserRef {
  const factory({required String uuid, required String displayName}) = _UserRef;
}

/// A participant's review of a pull request.
enum ReviewState { approved, changesRequested, none }

@freezed
abstract class Participant with _$Participant {
  const factory({required String userUuid, required ReviewState state}) =
      _Participant;
}

/// A pull request as shown in lists. [participants] is only filled where a
/// list needs review states (the Inbox).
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

  /// What identifies this pull request: ids are unique per repository.
  (RepositoryRef, int) get key => (repository, id);

  /// The review state of [userUuid], or [ReviewState.none].
  ReviewState reviewStateOf(String userUuid) {
    for (final participant in participants) {
      if (participant.userUuid == userUuid) return participant.state;
    }
    return ReviewState.none;
  }

  /// This pull request with [userUuid]'s review set to [state].
  PullRequestSummary withReviewState(String userUuid, ReviewState state) =>
      copyWith(
        participants: [
          for (final participant in participants)
            if (participant.userUuid != userUuid) participant,
          Participant(userUuid: userUuid, state: state),
        ],
      );
}
