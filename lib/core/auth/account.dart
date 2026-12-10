import 'package:freezed_annotation/freezed_annotation.dart';

part 'account.freezed.dart';

/// The signed-in Bitbucket user. Per-account data is keyed by [uuid] (A2).
@freezed
abstract class Account with _$Account {
  const factory({required String uuid, required String displayName}) = _Account;
}
